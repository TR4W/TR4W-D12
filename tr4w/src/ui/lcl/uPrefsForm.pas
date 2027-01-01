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
unit uPrefsForm;
{$I ..\..\tr4w.inc}

{
  The Preferences window: define the station's HARDWARE once, then build
  PROFILES from it.

  NY4I's model, 2026-08-07: "TR4W has all this hardware it knows about and we
  build different profiles based on what combination of radios and keyers I
  want to use."  So there are LIBRARIES -- radios (uRadioConfigStore) and
  keyers (uKeyerConfigStore) -- and a profile REFERENCES entries in them by
  name.  A radio does not own a keyer, and a keyer is not a property of a
  radio: the pairing is the profile's business, which is why the CW output
  drop-down sits beside the radio drop-down in the profile group.

  This is the UI half of the radio-configuration work.  Everything it decides is
  delegated: uRadioConfigStore owns the data and its rules, uRadioConfigApply
  puts a profile on the air, uRadioRegistry says which radios exist and what
  they support.  This unit lays out controls and moves values between them and
  a store -- deliberately, so that a UI mistake cannot corrupt a configuration
  and so the layers below stay testable without it.

  MODELESS, ALWAYS.  ShowModal runs FMX's own message loop, which means TR4W's
  loop -- and therefore its key handling, CW timing and radio servicing -- is not
  running for as long as the dialog is up.  That is unacceptable during a
  contest, so both windows here are modeless, including the radio editor, which
  reports its result through a callback rather than a modal result.

  WORKING COPY.  The form edits a CLONE of the store.  Cancel throws the clone
  away and reloads from disk; OK and Apply validate, save, and activate.  An
  operator who opens Preferences mid-contest and changes their mind must not
  have altered anything by having looked.

  A DESIGNED FORM.  The layout lives in uPrefsForm.fmx and is edited in the IDE;
  this unit holds behaviour.  The .fmx was GENERATED from the running code-built
  form rather than hand-authored, so the designed layout started out identical to
  the one that had been tested.

  THE DESIGNER IS THE SOURCE OF THE ENGLISH UI (NY4I 2026-08-06).  Captions are
  typed in the Object Inspector and ship as typed; TranslateForm (uLCLTranslate)
  later overrides only the keys a language table supplies and falls through to
  the designed text otherwise.  Nothing here reassigns a caption at construction,
  because a caption that looks right in the designer and is silently replaced at
  run time is precisely the trap this form had.

  WHAT STAYS IN CODE.  Text that CHANGES at run time -- the active profile name,
  '(none)' in a combo, every message box -- is assigned at the point of use from
  the const block below.  So is all list POPULATION that depends on the store or
  the machine.  The nav sections are the exception and are designed: they are a
  fixed structure, identified by Tag.  See SelectFirstSection.
}

interface

uses
   SysUtils,
   Classes,
   LCLType,        // VK_ -- the search box's keys
   System.UITypes,
   uLCLFormHelpers,      // TStopwatch and the list/combo tag helpers
   Controls,
   Forms,
   StdCtrls,
   Spin,           // TSpinEdit -- the Appearance page's two size boxes
   uInputCaption,  // TInputCaption -- the Station page's captions (issue 278)
   Grids,          // TStringGrid -- the colors page is one grid, not 100 combos
   uSearchBox,     (* TSearchBox -- the cluster server picker *)
   ComCtrls,
   ExtCtrls,       // TPath -- the nav expander chevron
   Graphics,      // TBrushKind / TStrokeCap / TStrokeJoin for that chevron
   uRadioConfigStore,
   uRT21FindDialog,
   uKeyerConfigStore,
   uRadioEditForm,   // the Radio editor, its own unit since it is next to be designed
   uKeyerEditForm,   // the CW keying-device editor
   uUDPDestinationEditForm,   // one UDP destination, edited in isolation
   uExternalLoggerGrid,       // the External Logger page's grid editor (issue 220)
   uExternalLoggerService,    // TExternalLoggerSnapshot -- the grid's state query (226)
   uExternalDelivery,         // TDeliveryCounts -- the same query
   uUDPBroadcastConfig,       // the settings this panel edits
   uSettingsBinding,          // TSettingBindings -- a field on the form below
   uCommandHelp,              // TCommandHelp -- the bound controls' tooltips
   uPrefsSearch,              (* TPrefsSearchIndex -- a field below; TPrefsQuestion,
                                 the ranking, unit tested without a UI *)
   uSettingsRegistry,         (* TSettingBase -- the generated-row builders' parameter *)
   uStationFieldCheck,        (* StationFieldProblem; TStationFocusDestination, a
                                 method parameter type below *)
   uSettingsModel,            (* TStationFact, TStationFacts *)
   uStationFactChange,        (* TStationFactsShown -- a field below; and the
                                 Station page's "also this contest" rule *)
   uOpenLogExchange,          (* TOpenLogExchangeWatch -- a field below *)
  uTR4WStrings,
  utils_text;


const
   { How many timer ticks to spend getting the caret into a searched setting
     before giving up and saying so.  ~15 x 15 ms: long enough for a page that
     has just been shown to become focusable, short enough that a control which
     never will does not spin a timer for the life of the window. }
   FOCUS_MAX_TRIES = 15;

   { How far below the top of a scrolling page a searched setting is placed.
     Enough that it does not sit on the frame, little enough that the rows above
     it stay visible for context. }
   FOUND_ROW_MARGIN = 60;

type

   { Edits ONE TRadioDefinition.  It edits the caller's object directly and only
     when the operator accepts; the caller passes a clone if it wants a
     cancellable edit, which is what TPrefsForm does. }
   // PUBLISHED for streaming, exactly as TRadioEditForm is -- see that unit's
   // header.  A control binds to a field only when the field is published and
   // its name matches the component's Name; an event binds only when the
   // handler is a published method, because TWriter stores it BY NAME.
   { One row of the Station panel: the CFGCA command it edits, and the control
     that shows it.  A TABLE rather than thirty lines of copy-paste -- every
     field does the same thing, so the only per-field facts are the command name
     and the control, and those belong in data. }
   TStationField = record
      Command: string;
      Edit: TEdit;
   end;

   { What ForEachNavItem calls for each item. }
   { ONE SEARCHABLE SETTING.  Built by walking the bindings: the binding knows
     the key, the registry knows the caption and the legacy Ctrl-J name, and the
     control's parent panel knows which of the 27 sections it sits in.

     These live here rather than in uPrefsSearch because they name a TWinControl,
     and that unit is deliberately free of the LCL so the ranking can be unit
     tested without a UI framework. }
   TPrefsSearchEntry = record
      Caption: string;
      (* SectionName is the page's PATH in the navigation tree, parent first
        ('Hardware > CW keyers'), from TPrefsForm.SectionPathOf -- the result
        list's Where column. *)
      Command: string;       // the legacy Ctrl-J spelling, or ''
      (* More words the row answers to, matched like Command and never shown
        or used as a command (issue 264: the keyer library, whose settings are
        in the keyer editor, a form not built while Preferences is open). *)
      Keywords: string;
      (* The command's help text through uPrefsSearch.PrefsHelpWords, filled
        once when the index is built (issue 396); '' when there is none. *)
      HelpWords: string;
      SectionTag: NativeInt;
      SectionName: string;
      Control: TWinControl;
   end;

   TPrefsSearchHit = record
      Score: integer;
      Entry: integer;        // index into FSearchIndex
   end;

   TNavItemVisit = procedure (item: TTreeNode) of object;

   (* WHICH PAGE SHOWS A SETTING, when its key prefix is not the answer
     (issue 235).

     UI LOCATION IS NOT STORED IDENTITY.  A setting's key is where its value
     lives in settings\tr4w.json, and renaming one to move a control would be a
     settings migration.  So the key stays and this table says where the
     control goes: setting key -> page Tag, in the order the rows are shown.

     ONE TABLE, READ BY CONSTRUCTION, AND SEARCH NEEDS NO OTHER.  The prefix
     builders skip every key placed here, the placed pages build exactly the
     keys placed on them, and the search index takes a control's section from
     the panel the control was built on (SectionPanelFor) -- so a search hit
     and the page can never disagree, because there is nothing to disagree
     with.

     A class rather than a const table of records: Place refuses a key twice,
     which a record table cannot do.  The three arrays are written together, by
     Place alone, so they cannot fall out of step. *)
   TPrefsPlacements = class
   private
      FKeys: array of string;
      FPages: array of NativeInt;
      FGroups: array of string;
      FRefused: integer;
      function IndexOf(const aKey: string): integer;
   public
      (* False, and logged at Error, for a key already placed or a page of
        NAV_NONE: two homes for one setting would be two editors writing one
        value. *)
      function Place(const aKey: string; const aPageTag: NativeInt;
                     const aGroup: string = ''): boolean;
      (* The page a key is placed on, or NAV_NONE (0) when it is not placed. *)
      function PageOf(const aKey: string): NativeInt;
      function Count: integer;
      function Key(const aIndex: integer): string;
      function Page(const aIndex: integer): NativeInt;
      (* The heading the row sits under on its page, '' for none.  Rows of one
        group are placed together; a change of group starts a new heading. *)
      function Group(const aIndex: integer): string;
      (* How many Place calls were refused.  A refused placement leaves no trace
        in the table, so this is the only way a test can see one. *)
      property Refused: integer read FRefused;
   end;

   (* THE BROWSE BUTTON OF A GENERATED FILE ROW: the edit it fills and the
     dialog's title, as typed fields the button owns -- not a Tag, not a
     lookup by name.  Which row it serves is decided when it is built, by the
     handler it is given (TPrefsForm.FileBrowseHandlerFor). *)
   TPrefsFileBrowseButton = class(TButton)
   private
      FEdit: TEdit;
      FDialogTitle: string;
   public
      property Edit: TEdit read FEdit write FEdit;
      property DialogTitle: string read FDialogTitle write FDialogTitle;
   end;

   (* ONE ROW OF A HEADING'S OVERVIEW: a button naming a child page, carrying
     that page's nav Tag as a typed field.  A button because it takes focus
     and Tab, which a link-styled label cannot. *)
   TPrefsOverviewLink = class(TButton)
   private
      FPageTag: NativeInt;
   public
      property PageTag: NativeInt read FPageTag write FPageTag;
   end;

   TPrefsForm = class(TForm)
      edtSearch: TEdit;
      tvNav: TTreeView;
      (* Named so the placed blocks (issue 235) can anchor under them. *)
      layBands: TPanel;
      lblBandsHint: TLabel;
      layTwoRadio: TPanel;
      lblTwoRadioHint: TLabel;
      layHardware: TPanel;
      lblHardwareHeading: TLabel;
      lblHardwareInfo: TLabel;
      chkPTTViaCommands: TCheckBox;
      chkPTTLockout: TCheckBox;
      layOperating: TPanel;
      lblOperatingHeading: TLabel;
      lblOperatingInfo: TLabel;
      chkAutoReturnToCQ: TCheckBox;
      chkEscapeExitsSAP: TCheckBox;
      chkLeaveCursorInCall: TCheckBox;
      chkLogWithSingleEnter: TCheckBox;
      chkSpaceBarDupeCheck: TCheckBox;
      chkConfirmEditChanges: TCheckBox;
      chkAutoQSONumberDecrement: TCheckBox;
      lblSCPMatchHeading: TLabel;
      chkPossibleCalls: TCheckBox;
      chkNameFlag: TCheckBox;
      chkCallWindowShowAllSpots: TCheckBox;
      chkSwapPacketSpotRadios: TCheckBox;
      lblLogFilesHeading: TLabel;
      chkCheckLogFileSize: TCheckBox;
      chkUnknownCountryFile: TCheckBox;
      chkUpdateRestartFile: TCheckBox;
      laySO2RBox: TPanel;
      lblSO2RBoxHeading: TLabel;
      chkYCCCSO2R: TCheckBox;
      grpHeadphones: TGroupBox;
      rbHeadphonesNormal: TRadioButton;
      rbHeadphonesSymmetric: TRadioButton;
      rbHeadphonesSpatial: TRadioButton;
      chkBlend: TCheckBox;
      spnBlend: TSpinEdit;
      chkLatch: TCheckBox;
      chkSplitStereo: TCheckBox;
      lblHeadphonesNoBox: TLabel;
      layContent: TPanel;
      lblPlaceholder: TLabel;

      lblMyRadios: TLabel;
      lstRadios: TListBox;
      btnAdd: TButton;
      btnEdit: TButton;
      btnDuplicate: TButton;
      btnRemove: TButton;

      grpProfile: TGroupBox;
      cbxProfile: TSearchBox;
      btnNewProfile: TButton;
      btnRenameProfile: TButton;
      btnDeleteProfile: TButton;
      lblRadio1: TLabel;
      cbxRadio1: TSearchBox;
      lblCWOutput1: TLabel;
      cbxCW1: TSearchBox;
      chkSpeedSync1: TCheckBox;
      lblRadio2: TLabel;
      cbxRadio2: TSearchBox;
      lblCWOutput2: TLabel;
      cbxCW2: TSearchBox;
      chkSpeedSync2: TCheckBox;
      chkSO2R: TCheckBox;
      lblActive: TLabel;
      btnActivate: TButton;

      chkAutoConnect: TCheckBox;
      layRadios: TPanel;

      // --- TCI Server (Tag = NAV_TCISERVER) ----------------------------------
      // Its OWN section, beside Web Server, because that is what it is: a
      // network service TR4W offers to other programs.  Not a radio -- it
      // exposes whichever radio is ACTIVE, which is the point of trx 0 / trx 1
      // -- and not external software either.  The enable check box MOVED here
      // off Hardware rather than being duplicated: enable in one place and port
      // in another is exactly the split this settings pass exists to remove.
      layTCIServer: TPanel;
      chkTCIServer: TCheckBox;
      // Sits beside the enable box rather than in the paragraph below it: the
      // scope is the thing an operator needs at the moment of ticking, and
      // "Enable the TCI server" on its own reads as though it already permits
      // what the second checkbox controls. (NY4I, 2026-08-14.)
      lblTCIServerScope: TLabel;
      lblTCIIntro: TLabel;
      lblTCIPort: TLabel;
      edtTCIPort: TEdit;
      chkTCIBindAll: TCheckBox;
      lblTCIBindAllWarning: TLabel;
      lblTCIMaxTx: TLabel;
      edtTCIMaxTx: TEdit;
      lblTCIMaxTxUnits: TLabel;
      lblTCIMaxTxHint: TLabel;
      lblTCILogHint: TLabel;

      // --- Station (Tag = NAV_STATION) ----------------------------------------
      // The TR4QT station pane combined with TR4W's MY* commands, per
      // docs/Settings Design Proposal.md.  ONE control for MY STATE: 'MY QTH'
      // is the same global (@MyState), a back-compat alias.
      //
      // THE ROW CAPTIONS ARE WINDOWED (TInputCaption), NOT TLabel (issue 278). A TLabel
      // has no window, so Windows UI Automation reported every box here as
      // unnamed. A TStaticText is a Win32 STATIC, and UIA names an edit from
      // the static immediately ABOVE it in z-order (measured on plain Win32
      // windows, 2026-11-13) -- but only a window that ANSWERS as a static,
      // which the LCL's own STATIC does not (it says DLGC_WANTALLKEYS like
      // every LCL window). So they are TInputCaption, a TStaticText that adds
      // the static bit (uInputCaption, which says why).
      //
      // SO EACH CAPTION COMES AFTER ITS INPUT IN THE .lfm. The LCL keeps a
      // parent's children in the REVERSE of window z-order -- the last child
      // is the top window (win32wscontrols.pp, SetChildZPosition) -- so the
      // caption streamed after its input is the window above it. Streamed
      // before it, the window above each box was the NEXT row's caption, and
      // UIA would have called the Callsign box "First name". Do not reorder
      // them; uTestPrefsPlacement checks the windows. Tab order is TabOrder,
      // not stream order, and the captions take no Tab stop.
      //
      // The names are still lblMy*: the form translator keys a caption by
      // component name (tprefsform.lblmycall.caption), not by class.
      layStation: TPanel;
      lblStationHeading: TLabel;
      lblContestHeading: TLabel;
      lblStationHint: TLabel;
      (* THE ONE LINE THAT SAYS WHICH STATION FIELD IS WRONG AND WHY -- no
        dialog (NY4I, 2026-11-16: a modal is "a very old school way to alert a
        user"). Empty when every field is right. *)
      lblStationProblem: TLabel;
      (* WHICH VALUES ARE THE OPEN CONTEST'S, AND THE STATION'S DEFAULT FOR
        EACH -- shown only while one the page shows differs from the default
        (uStationFactChange.TStationFactsShown; NY4I's bench, 2026-11-17).
        The text is set in code from uAppStrings. *)
      lblStationContestNote: TLabel;
      (* Opens the contest values window (uContestValuesForm), where each
        value the contest states is seen beside the station's and can be
        changed or made to follow the station again. *)
      btnContestValues: TButton;
      lblMyContinent: TInputCaption;
      cbxMyContinent: TSearchBox;
      lblMyCall: TInputCaption;
      edtMyCall: TEdit;
      lblMyName: TInputCaption;
      edtMyName: TEdit;
      lblMyGrid: TInputCaption;
      edtMyGrid: TEdit;
      lblMyZone: TInputCaption;
      edtMyZone: TEdit;
      lblMyITUZone: TInputCaption;
      edtMyITUZone: TEdit;
      lblMyState: TInputCaption;
      edtMyState: TEdit;
      lblMySection: TInputCaption;
      edtMySection: TEdit;
      lblMyCountry: TInputCaption;
      edtMyCountry: TEdit;
      lblMyPostalCode: TInputCaption;
      edtMyPostalCode: TEdit;
      lblMyCheck: TInputCaption;
      edtMyCheck: TEdit;
      lblMyPrec: TInputCaption;
      edtMyPrec: TEdit;
      lblMyFDClass: TInputCaption;
      edtMyFDClass: TEdit;
      lblMyFOCNumber: TInputCaption;
      edtMyFOCNumber: TEdit;
      lblMyIOTA: TInputCaption;
      edtMyIOTA: TEdit;
      (* NO MY PARK: the station has no park (issue 512, NY4I 2026-12-22).
        Parks are the POTA log's -- New Contest, or Tools > This contest's
        values. *)
      lblMyLicenseYear: TInputCaption;
      edtMyLicenseYear: TEdit;
      (* MY PREFECTURE and MY POWER CLASS (2026-11-23, the ALL JA): contest
        exchange facts, so the right column, below the license year. *)
      lblMyPrefecture: TInputCaption;
      edtMyPrefecture: TEdit;
      lblMyPowerClass: TInputCaption;
      edtMyPowerClass: TEdit;
      (* MY MEMBER NO (schema 15, 2026-12-10): a club member number, the same
        column, below the power class. *)
      lblMyMemberNo: TInputCaption;
      edtMyMemberNo: TEdit;
      (* MY BRANCH NUMBER (issue 320), the Jock White Field Day's. *)
      lblMyBranchNumber: TInputCaption;
      edtMyBranchNumber: TEdit;
      (* MAIN CALLSIGN, DESIGNED HERE (issue 278). It was the one generated row
        on this page, and a generated row's caption is a TLabel -- no window,
        so UI Automation named the box nothing. Designed, it gets the same
        windowed caption as the rows above, streamed after its input. The
        heading and the caption are set in code (BindMainCallsign) from the
        registered setting and the group's resourcestring, so a language
        reaches them; the .lfm text is a placeholder. *)
      lblMainCallHeading: TLabel;
      edtMainCallsign: TEdit;
      lblMainCallsign: TInputCaption;

      // --- External Software (Tags 16..19) ------------------------------------
      // Four children of the External Software node.  DXLab has no settings of
      // its own -- see its panel -- and is present because operators look for it.
      layWSJTX: TPanel;
      layExternalLogger: TPanel;
      btnAddExternalLogger: TButton;
      grdExternalLoggers: TStringGrid;
      layDXLab: TPanel;
      layMMTTY: TPanel;
      lblWSJTXHeading: TLabel;
      lblWSJTXPort: TLabel;
      lblWSJTXMulticast: TLabel;
      lblWSJTXRestart: TLabel;
      lblWSJTXTCIHint: TLabel;
      lblLoggerHeading: TLabel;
      lblLoggerType: TLabel;
      lblLoggerAddress: TLabel;
      lblLoggerPort: TLabel;
      lblLoggerRestart: TLabel;
      lblLoggerStatus: TLabel;
      lblDXLabHeading: TLabel;
      lblDXLabInfo: TLabel;
      lblDXLabInfo2: TLabel;
      lblSpotCollectorHint: TLabel;
      lblMMTTYHeading: TLabel;
      lblMMTTYEngine: TLabel;
      lblMMTTYHint: TLabel;
      chkWSJTXEnabled: TCheckBox;
      chkWSJTXRadioControl: TCheckBox;
      chkWSJTXHighlights: TCheckBox;
      chkLoggerEnabled: TCheckBox;
      edtWSJTXPort: TEdit;
      edtWSJTXMulticast: TEdit;
      edtLoggerAddress: TEdit;
      edtLoggerPort: TEdit;
      edtMMTTYEngine: TEdit;
      cbxLoggerType: TSearchBox;
      btnBrowseMMTTY: TButton;

      // --- DX Cluster (Tag 3) and Band Map (Tag 20) ---------------------------
      layCluster: TPanel;
      lblClusterHeading: TLabel;
      lstClusters: TListBox;
      btnAddCluster: TButton;
      btnRemoveCluster: TButton;
      btnUseCluster: TButton;
      lblActiveCluster: TLabel;
      lblClusterName: TLabel;
      edtClusterName: TEdit;
      (* Why the name typed is not taken (issue 514); '' while it is. *)
      lblClusterNameNote: TLabel;
      lblClusterServer: TLabel;
      // FreeText: this field has to accept a server that is not in
      // TRCLUSTER.DAT -- a club node, or a private one.
      cbxClusterServer: TSearchBox;
      lblClusterServerHint: TLabel;
      lblClusterLogin: TLabel;
      edtClusterLogin: TEdit;
      lblClusterLoginHint: TLabel;
      lblClusterPassword: TLabel;
      edtClusterPassword: TEdit;
      lblClusterCommand: TLabel;
      lblClusterCommandHint: TLabel;
      lblClusterGlobalHeading: TLabel;
      chkSpotCollector: TCheckBox;
      lblClusterNote: TLabel;
      layBandMap: TPanel;
      lblBandMapHeading: TLabel;
      lblBandMapDecay: TLabel;
      edtBandMapDecay: TEdit;
      lblBandMapDecayUnits: TLabel;
      lblBandMapGuard: TLabel;
      edtBandMapGuard: TEdit;
      lblBandMapGuardUnits: TLabel;
      lblBandMapLimit: TLabel;
      edtBandMapLimit: TEdit;
      lblBandMapLimitUnits: TLabel;
      lblBandMapNote: TLabel;
      chkBandMapDupes: TCheckBox;
      chkBandMapMultsOnly: TCheckBox;
      chkBandMapAllBands: TCheckBox;
      chkBandMapAllModes: TCheckBox;
      chkBandMapCQ: TCheckBox;
      chkBandMapCallWindow: TCheckBox;
      chkBandMapSO2R: TCheckBox;
      chkBandMapGHz: TCheckBox;
      chkBandMapFilterDigital: TCheckBox;
      chkBandMapCenterOnRadio: TCheckBox;
      chkBandMapSortByBeam: TCheckBox;

      // --- SCP (4), Network (6), Appearance (7), Backup (9) -------------------
      laySCP: TPanel;
      layNetwork: TPanel;
      layAppearance: TPanel;
      layBackup: TPanel;
      lblSCPHeading: TLabel;
      lblSCPMinLetters: TLabel;
      lblSCPMinLettersUnits: TLabel;
      lblSCPCountry: TLabel;
      lblSCPHint: TLabel;
      lblSCPFileHint: TLabel;
      lblNetHeading: TLabel;
      lblNetAddress: TLabel;
      lblNetPort: TLabel;
      lblNetPassword: TLabel;
      lblNetTailcat: TLabel;
      lblNetTailcatHint: TLabel;
      lblNetComputerID: TLabel;
      lblNetComputerIDHint: TLabel;
      lblNetHint: TLabel;
      lblAppearHeading: TLabel;
      lblMainFont: TLabel;
      lblFontSize: TLabel;
      lblAppearHint: TLabel;
      lblBackupHeading: TLabel;
      lblBackupEvery: TLabel;
      lblBackupEveryUnits: TLabel;
      lblBackupFile: TLabel;
      lblBackupHint: TLabel;
      cbxSCPMinLetters: TSearchBox;
      edtSCPCountry: TEdit;
      edtNetAddress: TEdit;
      edtNetPort: TEdit;
      edtNetPassword: TEdit;
      edtNetTailcat: TEdit;
      edtNetComputerID: TEdit;
      (* THE APPEARANCE PAGE'S FONT (2026-11-21): a read-only summary whose
        own Font holds the chosen face and weight, a button that opens the
        LCL's TFontDialog, and an up/down box for FONT SIZE (a 0..2 step).
        WINDOW SIZE's box went when it was retired (plan stage e6): the main
        window's text scale follows its width. *)
      edtFontFace: TEdit;
      btnChooseFont: TButton;
      spnFontSize: TSpinEdit;
      edtBackupEvery: TEdit;
      edtBackupFile: TEdit;
      chkNetAutoSync: TCheckBox;
      chkNetUseTailcat: TCheckBox;
      btnBrowseBackup: TButton;

      // --- Operating leaves, CW sending, and the DX cluster additions ---------
      // Declared because a binding or a handler touches them.  Labels and the
      // nav items are not: labels are decoration, and nav items are found by Tag.
      chkCWEnable: TCheckBox;
      chkCWSpeedFromDatabase: TCheckBox;
      cbxCWSpeedIncrement: TSearchBox;
      edtCWTone: TEdit;
      chkClusterAtStartup: TCheckBox;
      edtClusterCommand: TEdit;
      chkHamScoreEnable: TCheckBox;
      edtHamScoreURL: TEdit;
      btnHamScoreTest: TButton;
      lblHamScoreTestResult: TLabel;
      lblHamScoreHttpNote: TLabel;
      chkHamScoreVerify: TCheckBox;
      chkScoreVerify: TCheckBox;
      lblScoreVerifyNote: TLabel;
      edtHamScoreUser: TEdit;
      edtHamScorePass: TEdit;
      chkHamScoreContact: TCheckBox;
      edtScorePostURL: TEdit;
      btnScorePostTest: TButton;
      lblScorePostTestResult: TLabel;
      edtScoreReadURL: TEdit;
      btnScoreReadTest: TButton;
      lblScoreReadTestResult: TLabel;
      chkSayHiEnable: TCheckBox;
      edtSayHiCutoff: TEdit;
      chkKeypadCWMemories: TCheckBox;
      cbxLeadingZeros: TSearchBox;
      edtLeadingZeroChar: TEdit;
      cbxDitDah: TSearchBox;
      edtWeight: TEdit;
      chkFarnsworth: TCheckBox;
      edtFarnsworthSpeed: TEdit;
      chkHFBands: TCheckBox;
      chkWARCBands: TCheckBox;
      chkVHFBands: TCheckBox;
      chkTwoRadioMode: TCheckBox;
      chkAltDBuffer: TCheckBox;
      chkAltDCQ: TCheckBox;
      chkAlwaysBlindCQ: TCheckBox;
      chkSkipActiveBand: TCheckBox;
      chkInBandLockout: TCheckBox;
      chkQSYInactive: TCheckBox;
      chkSwapRelaySense: TCheckBox;
      chkWaitForStrength: TCheckBox;
      chkMultiMultsOnly: TCheckBox;
      chkIntercomFile: TCheckBox;
      chkNetAutoConnect: TCheckBox;
      chkNetShareSpots: TCheckBox;

      // --- Rotators (Tag = NAV_ROTATORS) --------------------------------------
      layRotators: TPanel;
      lblMyRotators: TLabel;
      lstRotators: TListBox;
      btnAddRotator: TButton;
      btnRemoveRotator: TButton;
      lblRotatorName: TLabel;
      edtRotatorName: TEdit;
      lblRotatorType: TLabel;
      cbxRotatorType: TSearchBox;
      lblRotatorPort: TLabel;
      cbxRotatorPort: TSearchBox;
      lblRotatorBaud: TLabel;
      edtRotatorBaud: TEdit;
      lblRotatorBaudHint: TLabel;
      lblRotatorIP: TLabel;
      edtRotatorIP: TEdit;
      btnFindRotator: TButton;
      lblRotatorUDP: TLabel;
      edtRotatorUDP: TEdit;
      lblRotatorTCP: TInputCaption;
      edtRotatorTCP: TEdit;
      lblRotatorBandsHint: TLabel;
      lblRotatorNote: TLabel;

      // --- Antennas (Tag = NAV_ANTENNAS) -------------------------------------
      layAntennas: TPanel;
      lblMyAntennas: TLabel;
      lstAntennas: TListBox;
      btnAddAntenna: TButton;
      btnRemoveAntenna: TButton;
      lblAntennaName: TLabel;
      edtAntennaName: TEdit;
      lblAntennaBands: TLabel;
      edtAntennaBands: TEdit;
      lblAntennaBandsHint: TLabel;
      lblAntennaOffset: TLabel;
      edtAntennaOffset: TEdit;
      lblAntennaOffsetHint: TLabel;
      lblAntennaBeamwidth: TLabel;
      edtAntennaBeamwidth: TEdit;
      lblAntennaBeamwidthHint: TLabel;
      lblAntennaTurnedBy: TLabel;
      cbxAntennaRotator: TSearchBox;
      lblAntennaNote: TLabel;

      // --- Logging (Tag = NAV_LOGGING) ---------------------------------------
      // The ONE place for logging, which used to be spread across a level key,
      // three HamLib switches, a telnet switch, and TCI's own settings file
      // (NY4I: "our logging is all over the place").
      layLogging: TPanel;
      lblLogLevel: TLabel;
      cbxLogLevel: TSearchBox;
      lblLogLevelHint: TLabel;
      lblDetailLogs: TLabel;
      chkTelnetDebug: TCheckBox;
      chkTCIDebug: TCheckBox;
      chkHamLibDebug: TCheckBox;
      chkHamLibTrace: TCheckBox;
      chkHamLibAsyncOnly: TCheckBox;
      lblHamLibRestart: TLabel;
      btnOpenLogFile: TButton;
      lblLogFilePath: TLabel;

      // --- CW section (Tag = NAV_CW), the CW TR4W sends ----------------------
      layCW: TPanel;
      lblCWKeyersPointer: TLabel;
      (* Hardware > CW keyers (Tag = NAV_KEYERS), the keying-device library.
        Its own page since issue 264: a WinKeyer is hardware to an operator. *)
      layKeyers: TPanel;
      lblKeyersCWPointer: TLabel;
      chkCWMessagesChainable: TCheckBox;
      chkTuneWithDits: TCheckBox;
      chkSendFourLetterCall: TCheckBox;
      chkIncludeFKeyNumber: TCheckBox;
      lblMainWindowHeading: TLabel;
      chkNoBorder: TCheckBox;
      chkNoCaption: TCheckBox;
      chkNoColumnHeader: TCheckBox;
      chkShowGridlines: TCheckBox;
      chkShowContestTimeLeft: TCheckBox;
      (* THE DISPLAY LANGUAGE. Bound like any other setting; its items are
        captions ('Deutsch (de)') over catalogue codes -- see
        TSettingBase.ValueCaption. *)
      lblLanguage: TLabel;
      cbxLanguage: TSearchBox;
      lblLanguageHint: TLabel;
      layAudio: TPanel;
      lblAudioHeading: TLabel;
      lblAudioInfo: TLabel;
      lblDVKHeading: TLabel;
      chkDVKEnable: TCheckBox;
      chkDVKLocalizedMessages: TCheckBox;
      chkUseRecordedSigns: TCheckBox;
      lblDVKPath: TLabel;
      edtDVKPath: TEdit;
      lblDVKRecorder: TLabel;
      edtDVKRecorder: TEdit;
      (* THE MP3 CARD IS GONE, 2026-09-19, with MP3 RECORDER ENABLE, MP3 PATH
        and MP3 PLAYER -- three settings nothing had read since the recorder
        was deleted on 2026-09-07. So is the note below it about the bit rate
        and length, which were withdrawn the same day. *)
      { The cards. Two panels each: a hairline-coloured outer and a white
        inner one pixel inside it, which is how the LCL draws a 1px border
        without owner-drawing. Published because they are streamed. }
      cardDVK: TPanel;
      cardDVKInner: TPanel;
      btnBrowseDVKPath: TButton;
      btnBrowseDVKRecorder: TButton;
      layPaddlePTT: TPanel;
      lblPaddlePTTHeading: TLabel;
      lblPaddlePTTInfo: TLabel;
      lblPaddleGroup: TLabel;
      lblPaddleSpeed: TLabel;
      edtPaddleSpeed: TEdit;
      lblPaddleSpeedUnits: TLabel;
      lblPaddleTone: TLabel;
      edtPaddleTone: TEdit;
      lblPaddleToneUnits: TLabel;
      lblPaddleHold: TLabel;
      edtPaddleHold: TEdit;
      lblPaddleHoldUnits: TLabel;
      chkSwapPaddles: TCheckBox;
      lblPTTGroup: TLabel;
      chkPTTEnable: TCheckBox;
      lblPTTDelay: TLabel;
      edtPTTDelay: TEdit;
      lblPTTDelayUnits: TLabel;
      chkNoPollDuringPTT: TCheckBox;
      lblPaddlePortNote: TLabel;
      lblMyKeyers: TLabel;
      lstKeyers: TListBox;
      btnAddKeyer: TButton;
      btnEditKeyer: TButton;
      btnDuplicateKeyer: TButton;
      btnRemoveKeyer: TButton;
      lblKeyerHint: TLabel;

      btnOK: TButton;
      btnCancel: TButton;
      btnApply: TButton;

      // --- UDP section (Tag = NAV_UDPBROADCAST) -------------------------------
      layUDP: TPanel;
      chkUDPEnabled: TCheckBox;
      lblUDPDestinations: TLabel;
      lstUDPDestinations: TListBox;
      btnUDPAdd: TButton;
      btnUDPEdit: TButton;
      btnUDPRemove: TButton;
      btnUDPTest: TButton;
      chkUDPAllQSOs: TCheckBox;
      lblUDPHint: TLabel;

      procedure AddExternalLoggerClick(Sender: TObject);
      procedure HeadphoneModeChange(Sender: TObject);
      procedure tvNavChange(Sender: TObject);
      procedure tvNavExpanded(Sender: TObject; Node: TTreeNode);
      // CLICKING AN ALREADY-SELECTED PARENT TOGGLES IT.  Without this a branch
      // can be opened but not closed by the same click that opened it: the
      // expand lives in tvNavChange, which only fires when the SELECTION
      // changes, and clicking the selected row changes nothing (NY4I,
      // 2026-08-21).  MouseDOWN deliberately -- the selection has not moved yet,
      // so tvNav.Selected still names the row that was already selected, which
      // is the whole test.
      procedure tvNavMouseDown(Sender: TObject; Button: TMouseButton;
                               Shift: TShiftState; X, Y: integer);

      { PUBLISHED because the RESOURCE binds them by name -- TWriter stores an
        event as a string and the loader looks it up in published RTTI. Declared
        anywhere else, as these briefly were, the .lfm streams until it reaches
        OnChange and then fails: the same RTE 217 that made Preferences
        unopenable for a day. Lint-FormFields caught it here instead. }
      procedure edtSearchChange(Sender: TObject);
      (* The Station page's "This contest's values..." button. *)
      procedure btnContestValuesClick(Sender: TObject);
      procedure edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      (* Focus left the box: the result list closes (a hit's own activation
        moves the focus too, after it has hidden the list). *)
      procedure edtSearchExit(Sender: TObject);
      procedure btnAddClick(Sender: TObject);
      procedure btnEditClick(Sender: TObject);
      procedure btnDuplicateClick(Sender: TObject);
      procedure btnRemoveClick(Sender: TObject);
      procedure lstRadiosDblClick(Sender: TObject);
      procedure btnAddKeyerClick(Sender: TObject);
      procedure btnEditKeyerClick(Sender: TObject);
      procedure btnDuplicateKeyerClick(Sender: TObject);
      procedure btnRemoveKeyerClick(Sender: TObject);
      procedure lstKeyersDblClick(Sender: TObject);
      procedure btnNewProfileClick(Sender: TObject);
      procedure btnRenameProfileClick(Sender: TObject);
      procedure btnDeleteProfileClick(Sender: TObject);
      procedure cbxProfileChange(Sender: TObject);

      // ONE HANDLER PER CONTROL, named the way the IDE names them, each a thin
      // adapter over a private method that takes what it needs as PARAMETERS
      // (NY4I 2026-08-08).  The alternative -- one handler shared by several
      // controls, working out from Sender which one fired -- is a dispatcher
      // wearing an event handler's signature: the compiler cannot check an
      // untyped TObject comparison, and pointing a new control at it silently
      // takes the else branch.  Sharing is only safe where the body ignores
      // Sender entirely, and then it saves nothing worth the ambiguity.
      procedure cbxCW1Change(Sender: TObject);
      procedure cbxCW2Change(Sender: TObject);
      procedure chkSpeedSync1Change(Sender: TObject);
      procedure chkSpeedSync2Change(Sender: TObject);
      procedure chkSO2RChange(Sender: TObject);
      procedure chkAutoConnectChange(Sender: TObject);
      procedure edtHamScoreURLChange(Sender: TObject);
      procedure chkHamScoreVerifyChange(Sender: TObject);
      procedure edtScorePostURLChange(Sender: TObject);
      procedure chkScoreVerifyChange(Sender: TObject);
      procedure chkTCIServerChange(Sender: TObject);
      procedure cbxLogLevelChange(Sender: TObject);
      procedure btnBrowseMMTTYClick(Sender: TObject);
      procedure btnBrowseDVKPathClick(Sender: TObject);
      procedure btnBrowseDVKRecorderClick(Sender: TObject);
      { The pickers themselves. ONE handler per button, each
        delegating with explicit arguments -- no branching on
        Sender, which is the house rule and what keeps a rename
        from silently repointing a button at the wrong edit. }
      procedure BrowseForFolder(const aEdit: TEdit; const aTitle: string);
      function  BrowseForFile(const aTitle, aFilter, aInitialDir,
                              aStartFile: string; out aPicked: string): boolean;
      procedure btnBrowseBackupClick(Sender: TObject);
      procedure btnChooseFontClick(Sender: TObject);
      // OnSelectionChange, NOT OnChange -- and hence the extra parameter.  An
      // LCL TListBox has no OnChange at all (TComboBox does, which is why only
      // the two list boxes differ), so this is TSelectionChangeEvent; `User` is
      // True when the operator moved the selection and False when code did.
      // Both handlers ignore it deliberately: re-showing the selected item's
      // fields is correct either way.
      procedure lstClustersChange(Sender: TObject; User: boolean);
      procedure cbxClusterServerChange(Sender: TObject);
      procedure cbxClusterServerEnter(Sender: TObject);
      // ONE HANDLER PER CONTROL, each delegating to the same capture routine --
      // the house pattern, and NOT one handler branching on Sender.  These were
      // missing entirely until 2026-08-11: the capture routine existed and was
      // correct, but nothing in the .fmx ever called it, so every one of these
      // fields was typed into and silently discarded (NY4I lost a password that
      // way).  Delphi cannot warn about this -- an unreferenced published method
      // is just an unused method -- which is why Lint-FormEvents now exists.
      procedure edtClusterNameChange(Sender: TObject);
      procedure edtClusterLoginChange(Sender: TObject);
      procedure edtClusterPasswordChange(Sender: TObject);
      procedure edtClusterCommandChange(Sender: TObject);
      procedure btnAddClusterClick(Sender: TObject);
      procedure btnRemoveClusterClick(Sender: TObject);
      procedure btnUseClusterClick(Sender: TObject);
      // TSelectionChangeEvent -- see lstClustersChange above.
      procedure lstRotatorsChange(Sender: TObject; User: boolean);
      procedure cbxRotatorTypeChange(Sender: TObject);
      procedure cbxRotatorPortChange(Sender: TObject);
      procedure edtRotatorNameChange(Sender: TObject);
      procedure edtRotatorBaudChange(Sender: TObject);
      procedure RotatorEndpointChange(Sender: TObject);
      procedure edtRotatorUDPChange(Sender: TObject);
      procedure btnAddRotatorClick(Sender: TObject);
      procedure btnRemoveRotatorClick(Sender: TObject);
      procedure lstAntennasChange(Sender: TObject; User: boolean);
      procedure AntennaFieldChange(Sender: TObject);
      procedure btnAddAntennaClick(Sender: TObject);
      procedure btnRemoveAntennaClick(Sender: TObject);
      procedure cbxAntennaRotatorChange(Sender: TObject);
      procedure btnOpenLogFileClick(Sender: TObject);

      // MUST live here, with the other streamed handlers.  The .fmx stores an
      // event as the NAME of a PUBLISHED method; declared in a private section
      // it does not resolve, and the form fails to load at run time with
      // "Error reading cbxRadio1.OnChange: Invalid property value" -- no
      // compile error anywhere (NY4I, 2026-08-08).
      procedure cbxRadio1Change(Sender: TObject);
      procedure cbxRadio2Change(Sender: TObject);
      procedure btnActivateClick(Sender: TObject);

      // --- UDP section --------------------------------------------------------
      procedure btnUDPAddClick(Sender: TObject);
      procedure btnUDPEditClick(Sender: TObject);
      procedure btnUDPRemoveClick(Sender: TObject);
      procedure btnUDPTestClick(Sender: TObject);
      procedure lstUDPDestinationsDblClick(Sender: TObject);
      procedure chkUDPEnabledChange(Sender: TObject);
      procedure chkUDPAllQSOsChange(Sender: TObject);
      procedure chkTwoRadioModeChange(Sender: TObject);
      (* The options under Two radio mode are grey while it is off: they are
        not applied then (NY4I, 2026-11-28). *)
      procedure ShowTwoRadioEnables;
      (* "SO2R enabled" of the profile in use and "Two radio mode" are one value
        (issue 538): a tick in either is a tick in the other. *)
      procedure ShowTwoRadioModeInBothBoxes(aOn: boolean);
      (* Both boxes as the station is now, on opening with nothing unsaved: a
        function key can have changed it while the window was closed. *)
      procedure ReloadTwoRadioMode;

      procedure btnOKClick(Sender: TObject);
      procedure btnCancelClick(Sender: TObject);
      procedure btnApplyClick(Sender: TObject);
      procedure FormShow(Sender: TObject);
      procedure FormClose(Sender: TObject; var Action: TCloseAction);
   private
      (* The labels designed in the system's gray: the hints under a setting. *)
      FHintLabels: array of TLabel;
      procedure FindHintLabels;
      procedure NameDesignedInputs;
      procedure ApplyDrawnColors(Sender: TObject);
   private
      FLoggerLegacyStatus: string;
      procedure LoggerTypeChanged(Sender: TObject);
      procedure UpdateLoggerControls;
   private
      // STATE, not controls: nothing here is streamed, so it keeps the F prefix
      // and stays private.
      FStore: TRadioConfigStore;

      (* THE SEARCH BOX.  Not streamed: the results list is created in code, so
        it must not be a published field or Lint-FormFields would demand a
        component for it in the resource.

        A CHILD PANEL, NOT A POPUP FORM.  A popup would have to be shown
        without activating and hand focus back by hand; a child control simply
        never takes focus (the grid is csNoFocus). The overlay only needs to
        cover this window's own content, and Preferences is a fixed-size
        window, so there is nothing a popup would buy.

        THE GRID HOLDS THE ANSWER (uHowDoIForm is the pattern): each search
        replaces its Cells -- the caption and where it lives -- and it paints,
        selects and scrolls itself. FSearchHits is the typed identity of each
        row, filled in the same pass as the Cells: grid row i is
        FSearchHits[i]. The footer is a TLabel IN the panel, because a label
        on the form itself would paint underneath the tree and the pages. *)
      FSearchPanel: TPanel;
      FSearchGrid: TStringGrid;
      FSearchStatus: TLabel;
      (* Rows the grid shows without scrolling at the form's height; set by
        LayOutSearchOverlay on every search. *)
      FSearchFitRows: integer;
      (* Every AddStoreBackedToSearchIndex / AddHandWiredToSearchIndex call
        that produced no row, one per line; '' when each produced one. *)
      FSearchIndexFaults: string;
      FSearchHits: array of TPrefsSearchHit;
      FSearchIndexBuilt: boolean;
      FSearchIndex: array of TPrefsSearchEntry;
      (* THE RANKER over FSearchIndex, row for row: each row folded once
        when the index is built (uPrefsSearch.TPrefsSearchIndex). *)
      FSearchRanker: TPrefsSearchIndex;
      { Generated rows that are DISPLAY-ONLY and therefore deliberately not
        bound -- see AddGeneratedRows. They have no binding for BuildSearchIndex
        to walk, so they are collected here and appended to the index by hand.
        Without this, making them unsaveable would also make them unfindable,
        and "I can search and find every one of these" is a requirement. }
      FDisplayOnlyRows: array of TPrefsSearchEntry;
      { The CONTAINERS the generated sections created -- the pages, and the block
        panel added to a designed page. BuildBindings runs again on Cancel, so
        the generator runs again; without freeing these first the second pass
        raises "Duplicate name: a component named gen_… already exists" (NY4I hit
        exactly that, 2026-08-16). Containers only: freeing one frees its
        children, and tracking the children too would double-free them. }
      FGeneratedRoots: array of TControl;
      { The control a deep link or a search hit wants focused, held until
        QueueAsyncCall can act on it -- see FocusControlOnItsSection. }
      FPendingFocus: TWinControl;
      FFocusTimer: TTimer;
      FFocusTries: integer;

      { Controls bound to settings by KEY -- see uSettingsBinding.  Anything
        bound needs no load/save code of its own. }
      FBindings: TSettingBindings;

      { THE HELP TEXT THE BOUND CONTROLS SHOW ON HOVER -- help\help_<code>.po
        for the UI language in force, over English.  Loaded once per form:
        BuildBindings runs again, the catalogues do not change. }
      FCommandHelp: TCommandHelp;

      { WHAT EACH COMMAND READ WHEN THE PAGE LOADED (name=value).  A command
        absent from here was never loaded through CommandText, and ApplyIfChanged
        then writes it unconditionally -- the old behaviour. }
      FLoaded: TStringList;

      (* EACH STATION FIELD'S CURRENT PROBLEM, at StationFields' index ('' for
        none) -- what its red mark means, and what lblStationProblem says. *)
      FZonesFollowing: TStationFacts;
      FStationProblems: array of string;
      (* WHAT THE STATION PAGE SHOWS FOR EACH VALUE -- the contest's where it
        states one -- taken at load, kept current by each save, and what
        Save compares the boxes against (uStationFactChange). *)
      FStationShown: TStationFactsShown;
      (* THE FOCUS HOLD (see HoldStationFocusAsync). FHoldPending: one hold
        is queued, so a second exit does not queue another. FRestoringFocus:
        focus is being put back into field FHoldIndex, so the exit that move
        causes in the field being left is not the operator's and holds
        nothing -- two wrong fields cannot bounce focus between them. *)
      FHoldPending: boolean;
      FRestoringFocus: boolean;
      FHoldIndex: integer;
      // The keyer library, sharing settings\tr4w.json with the radios.
      // uTR4WConfigFile owns the root; neither store knows about the other.
      //
      // THE MODEL (NY4I 2026-08-07): TR4W knows about all the hardware, and a
      // PROFILE is a combination of it -- which radios and which keyers to use
      // together.  So the CW output belongs here beside the radio choice, not
      // on the radio itself.
      FKeyerStore: TKeyerConfigStore;
      FEditor: TRadioEditForm;
      // The keyer editor and its working copy. Modeless like the radio editor,
      // so the result arrives in a callback rather than on the next line.
      FKeyerEditor: TfrmKeyerEdit;
      { The colors page is ONE GRID, not a control per cell.

        It was 50 labels and 100 combo boxes, built when the form was
        constructed -- 150 windowed controls, each combo filled one item at a
        time.  That delayed opening PREFERENCES ITSELF by seconds and the page
        still drew empty (NY4I, 2026-08-21: "I stopped waiting for any of the
        color fields at 5 seconds").
        A TStringGrid with pick-list columns is one control with one editor,
        which is what uBandPlanForm already does for the same shape of data. }
      FColorGrid: TStringGrid;
      (* THE SPECIAL CALLS EDITOR (2026-12-20) on DX Cluster > Special calls:
        Call and Note boxes, the list under them, and one line that names what
        was not kept. Built in code with the page, so it holds no caption of
        its own. All are children of a generated root and are nil again
        whenever the roots are freed. *)
      FSpecialCallBox: TEdit;

      (* The station defaults of the Cabrillo header (issue 327): each box, its
        tag, and what it held when it was filled. *)
      FCabrilloBoxes: array of TWinControl;
      FCabrilloTags: array of string;
      FCabrilloLoaded: array of string;
      FSpecialNoteBox: TEdit;
      FSpecialGrid: TStringGrid;
      FSpecialMessage: TLabel;
      (* The list is being refilled: its row changes are not the operator's. *)
      FLoadingSpecialCalls: boolean;
      (* What the PROGRAM last put in the boxes: a chosen row's call and note, or
        '' when it cleared them. Boxes that still hold it were not typed in. *)
      FSpecialCallChosen: string;
      FSpecialNoteChosen: string;
      (* row -> its name in the colors section, owned: an element's mweName, or
        one of FUNCTION_KEY_COLOR_NAMES, whose cell shows a caption instead. *)
      FColorElements: TStringList;
      (* The two colors of each row as they are in force, "text|background":
        what a choice is compared with to know whether it changed anything. *)
      FColorsInForce: TStringList;
      { Set once, the first time the rows are known. See SizeColorColumns. }
      FColorColumnsSized: boolean;
      { THE VALUE BEING CHOSEN RIGHT NOW, before the grid has taken it. The
        sample paints from this so the preview follows the drop-down as it is
        used -- see ColorGridSetEditText. -1 when nothing is being edited. }
      FPreviewCol: integer;
      FPreviewRow: integer;
      FPreviewText: string;
      FPalette: TStringList;         // the colour spellings, owned; see ColorGridSelectEditor

      FKeyerEditTarget: TKeyerDefinition;
      FKeyerEditClone: TKeyerDefinition;
      FKeyerEditIsNew: boolean;
      // The definition currently being edited, and the clone the editor works
      // on.  Held as fields because the editor is modeless: the result arrives
      // later, in a callback, not on the next line.
      FEditTarget: TRadioDefinition;
      FEditClone: TRadioDefinition;
      FEditIsNew: boolean;
      (* The radio the next RefreshRadioList selects, by NAME: the one just
        added or renamed, whose new row the sorted list puts anywhere. '' keeps
        the row that was selected. Read once and cleared. *)
      FSelectRadioName: string;

      // The UDP broadcast settings, edited as a WORKING COPY like every other
      // library here: Cancel throws it away and reloads, Apply writes it and
      // hands it to the broadcaster.  It shares settings\tr4w.json with the
      // radios and keyers through uTR4WConfigFile, so one write covers all
      // three and they cannot drift apart.
      FUDPConfig: TUDPBroadcastConfig;
      FUDPEditor: TfrmUDPDestinationEdit;
      FUDPEditTarget: TUDPDestination;
      FUDPEditClone: TUDPDestination;
      FUDPEditIsNew: boolean;
      FRotatorFinder: TRT21FindButton;
      { HOW DEEP IN A LOAD WE ARE, not whether we are in one.
        A boolean here was cleared by whichever inner scope finished FIRST:
        ShowSelectedCluster and ShowSelectedRotator both ran inside
        construction's own load and both ended with Loading := False, so the
        rest of construction ran unguarded and the bindings' change events
        drove a full CaptureProfileFields over controls that had not been
        populated yet.  Three other call sites had each grown their own
        wasLoading save/restore to work around it.  A counter cannot be
        cleared by an inner scope, so none of them need to. }
      FLoadingDepth: integer;
      // The cluster directory is built once per program run, on first visit to
      // the DX Cluster section.  See LoadClusterServerList for the measurement.
      FClusterServersLoaded: boolean;
      { Where NoteRadiosNavItem leaves its answer.  A field rather than a
        captured local: the visitor is a method now, so it needs somewhere on
        the object to put the result. }
      FNavWanted: TTreeNode;

      // The navigation nodes, built by BuildNavTree rather than streamed.
      navStation: TTreeNode;
      navHardware: TTreeNode;
      navRadios: TTreeNode;
      navRotators: TTreeNode;
      navAntennas: TTreeNode;
      navSO2RBox: TTreeNode;
      navKeyers: TTreeNode;
      navCluster: TTreeNode;
      navOperating: TTreeNode;
      navBandMap: TTreeNode;
      navBands: TTreeNode;
      navOperatingCW: TTreeNode;
      navOnlineScoring: TTreeNode;
      navTwoRadio: TTreeNode;
      navSCP: TTreeNode;
      navUDPBroadcast: TTreeNode;
      navNetwork: TTreeNode;
      navAppearance: TTreeNode;
      navColors: TTreeNode;
      navLogging: TTreeNode;
      navBackup: TTreeNode;
      navContest: TTreeNode;
      navMessages: TTreeNode;       // issue 235's placed leaves
      navEntry: TTreeNode;
      navLogDisplay: TTreeNode;
      navFiles: TTreeNode;
      navBandMapWindow: TTreeNode;
      navClusterSpots: TTreeNode;
      navSpecialCalls: TTreeNode;
      navCWCharacters: TTreeNode;
      navPrintedLog: TTreeNode;
      navContestQTC: TTreeNode;     // the Contest leaves
      navContestQSO: TTreeNode;
      navContestQuickQSL: TTreeNode;
      navContestModes: TTreeNode;
      navContestInitialEx: TTreeNode;
      navContestMults: TTreeNode;
      navContestCabrillo: TTreeNode;
      navContestRules: TTreeNode;
      navCW: TTreeNode;
      navAudio: TTreeNode;
   navPaddlePTT: TTreeNode;
      navWebServer: TTreeNode;
      navTCIServer: TTreeNode;
      navExternalSoftware: TTreeNode;
      navWSJTX: TTreeNode;
      navExternalLogger: TTreeNode;
      FLoggerGrid: TExternalLoggerGrid;
      navDXLab: TTreeNode;
      navMMTTY: TTreeNode;
      navAdvanced: TTreeNode;
      // The construction phase timer -- a FIELD rather than a local so that the
      // phases inside RefreshProfileFields report against the same watch and the
      // numbers still sum to the total.  See LogPhase.
      FTiming: TStopwatch;
      FHeadphonesLoaded: string;      (* HeadphonesShown, as read from the box *)
      // Set by every edit, cleared by every successful save.  Without it,
      // closing with the window's X kept the edits in memory unsaved -- so
      // reopening showed them as though they had been saved, which is the worst
      // of both behaviours.
      FDirty: boolean;
      // FDirty is written from ten places.  A SETTER rather than ten calls to a
      // refresh routine, because the eleventh would be the one that forgot --
      // and a stale "Save" button is exactly the confusion this fixes.
      procedure SetDirty(const aValue: boolean);
      (* EDITS, or something typed that a save would add: a special call or a
        park. What Save is offered for and closing asks about. *)
      function  HasUnsavedWork: boolean;
      procedure ShowUnsavedWork;
      property Dirty: boolean read FDirty write SetDirty;

      { Bracket every routine that WRITES controls from the store.  Always in
        a try/finally: an exception between them would otherwise leave the form
        permanently unable to notice an edit. }
      function  GetLoading: boolean;
      procedure BeginLoading;
      procedure EndLoading;
      property Loading: boolean read GetLoading;

      procedure SelectFirstSection;

      function StoreFileName: string;
      function LegacyStoreFileName: string;
      procedure LoadStore;
      function SaveStore(out aError: string): boolean;
   private
      (* How many switched-on external loggers the last SaveStore left not
        working as saved (ApplyExternalLoggerConfiguration's answer). *)
      FLoggersNotApplied: integer;
      (* The station as it was before a Save wrote it, until that Save has said
        whether the open log keeps its exchange (issue 535). Kept over a Save
        that was refused after the Station page: the next one says it. *)
      FExchangeWatch: TOpenLogExchangeWatch;
      (* What the hand-wired pages refused in this Save, one line each, and the
        first control of them. ApplyIfChanged fills them, SaveStore says them. *)
      FPagesRefused: string;
      FFirstRefusedOnPage: TWinControl;
      (* LiveRotatorEndpointKey of the store as last loaded or saved. *)
      FSavedRotatorEndpoint: string;
   private

      procedure RefreshRadioList;
      procedure RefreshKeyerList;
      function SelectedKeyer: TKeyerDefinition;
      procedure KeyerEditorDone(const aAccepted: boolean);
      (* Who else uses a port, for the keyer editor's list. *)
      function KeyerPortNote(const aPort: string): string;
      // Profiles reference a keyer BY NAME, so a rename has to follow through
      // and a delete has to be refused while anything still points at it --
      // the same bookkeeping TRadioConfigStore does for radios.
      procedure RenameKeyerInProfiles(const aOldName, aNewName: string);
      function ProfilesUsingKeyer(const aName: string): string;
      procedure RefreshProfileCombo;
      (* The Station Profile page, from the profile chosen. *)
      procedure RefreshProfileFields;
      (* Every other page, from the running program and the store. What has been
        typed on them and not saved is gone, so only opening, Cancel and a
        profile just activated do this. *)
      procedure RefreshSettingPages;
      (* The lists of radios, keyers, profiles and destinations, and the
        Station Profile page: after one of them was edited. *)
      procedure RefreshLibraries;
      procedure RefreshAll;
      function CurrentProfile: TStationProfile;
      function SelectedRadio: TRadioDefinition;
      // Logging panel <-> store.  Separate from LoadStore/SaveStore only for
      // readability; they are called from exactly there.
      procedure LoadLoggingPanel;
      (* Into the form's own store only. *)
      procedure SaveLoggingPanel;
      procedure LoadTCIPanel;
      procedure SaveTCIPanel;

      // Station.  Save returns False when CFGCA refused any value, having told
      // the operator which -- a refused entry must not close silently.
      procedure FillFromAllowedValues(const aCombo: TSearchBox; const aCommand: string);
      (* The Appearance page's font summary and its two up/down boxes. *)
      procedure ShowChosenFont(const aFace: string; const aBold: boolean);
      procedure LoadSpinFromCommand(const aSpin: TSpinEdit; const aCommand: string);
      procedure BuildBindings;
      procedure ShowHamScorePlainHttpNote;
      procedure ShowScoreVerifyNote;
      procedure LoadClusterServerList;
      procedure ShowClusterDirectoryState;
      procedure LoadClusterList;
      { The blanket "something was edited" marker.  See HookDirtyMarkers. }
      procedure MarkDirty(Sender: TObject);
      procedure HookDirtyMarkers(const aRoot: TWinControl);
      procedure HookDirtyMarker(const aControl: TWinControl);
      function  ClusterIsActive(const aCluster: TClusterDefinition): boolean;
      procedure ShowClusterRow(const aIndex: integer;
                               const aCluster: TClusterDefinition);
      procedure RefreshClusterRows;
      procedure ShowRotatorRow(const aIndex: integer;
                               const aRotator: TRotatorDefinition);
      procedure ShowAllRotatorRows;
      procedure ShowActiveCluster;
      procedure ShowSelectedCluster;
      procedure CaptureSelectedCluster;
      function  ClusterNameIsTaken: boolean;
      procedure ShowClusterNameNote;
      procedure LoadRotatorList;
      procedure ShowSelectedRotator;
      procedure CaptureSelectedRotator;
      procedure LoadAntennaList;
      procedure ShowSelectedAntenna;
      procedure LoadAntennaRotators;
      procedure CaptureSelectedAntenna;
      function LiveRotatorsReadyToSave(out aError: string): boolean;
      procedure CancelRotatorFind;
      procedure UseFoundRotator(const aHost: string; aPort: integer);
      procedure LoadRemainingPanels;
      procedure SaveRemainingPanels;
      procedure LoadClusterPanels;
      procedure SaveClusterPanels;
      procedure ExternalLoggersChanged(Sender: TObject);
      procedure ShowExternalLoggerGrid;
      procedure EnsureLoggerGrid;
      function  QueryLoggerState(const aDeliveryId: string;
         out aSnapshot: TExternalLoggerSnapshot; out aCounts: TDeliveryCounts): boolean;
      procedure LoadExternalSoftwarePanels;
      procedure SaveExternalSoftwarePanels;
      function  CommandBool(const aCommand: string): boolean;
      { A command's STORED value -- the startup default the page edits. }
      function  CommandText(const aCommand: string): string;

      { Apply and store, but ONLY if this differs from what the page loaded. }
      function  ApplyIfChanged(const aCommand, aValue: string): boolean;
      (* Is aValue what the page LOADED for aCommand? The question
        ApplyIfChanged asks before writing; the Station check asks it to
        leave a derived MY ZONE / MY COUNTRY unjudged. *)
      function  LoadedValueIs(const aCommand, aValue: string): boolean;
      (* THE STATION FIELDS' FORMAT CHECK, inline -- see the block above
        StationFieldExit. *)
      function  StationFieldProblemOf(const aField: TStationField): string;
      procedure SetStationProblem(const aFields: TArray<TStationField>;
                                  aIndex: integer; const aProblem: string);
      procedure ShowStationProblem(const aFields: TArray<TStationField>;
                                   aPreferred: integer; aRefusedSave: boolean);
      function  CheckAllStationFields(const aFields: TArray<TStationField>): integer;
      function  StationPageReadyToSave: boolean;
      function  StationFieldIndex(const aFields: TArray<TStationField>;
                                  Sender: TObject): integer;
      procedure StationFieldExit(Sender: TObject);
      procedure StationFieldEnter(Sender: TObject);
      procedure StationFieldChange(Sender: TObject);
      (* A STATION FIELD'S VALUE, read (trimmed) and written. Every loop over
        StationFields goes through these. *)
      function  StationFieldText(const aField: TStationField): string;
      (* THE TWO ZONE BOXES (issue 530). One in FZonesFollowing holds what the
        country file gives for the callsign in the box above, not something the
        operator typed: it is written as "not stated" and follows the callsign. *)
      function  IsZoneField(const aField: TStationField; out aFact: TStationFact): boolean;
      function  StationFieldSaveText(const aField: TStationField): string;
      procedure FillFollowingZones;
      procedure SetStationFieldText(const aField: TStationField; const aText: string);
      function  StationFocusDestination: TStationFocusDestination;
      procedure HoldStationFocusAsync(aIndex: PtrInt);
      procedure WireStationFieldEvents;
      procedure ApplyMainCallsignCaptions;
      function  SetCommandBool(const aCommand: string; const aValue: boolean): boolean;
      procedure LoadStationPanel;
      function  SaveStationPanel: boolean;
      (* lblStationContestNote, from FStationShown: visible while a value the
        page shows is the contest's and differs from the station's default. *)
      procedure ShowStationContestNote;
      (* AFTER A STATION SAVE: each box shows what is now in force -- the
        contest's value where it states one (so "Station default only" puts
        the contest's value back), else what was typed -- and FStationShown
        is retaken, without marking the page dirty. *)
      procedure ShowStationValuesInForce;
      function  StationFields: TArray<TStationField>;
      function  MakeStationField(const aCommand: string; const aEdit: TEdit): TStationField;

      // The nav expander drawn as a chevron rather than the style's filled
      // triangle -- see the implementation.
      { Every nav item, expanded or not.  NOT GlobalCount -- see the
        implementation; that list stops at a collapsed parent. }
      { A METHOD POINTER, not TProc<T>.  Same change as the radio and rotator
        factories: `of object` names the owner of whatever the visitor touches,
        and it compiles without closures. }
      procedure ForEachNavItem(const aVisit: TNavItemVisit);

      { The Preferences search box -- see the SEARCH block in the implementation. }
      procedure BuildSearchIndex;
      procedure AddStationFieldsToSearchIndex(var aN: integer);
      (* The tooltips of the designed controls no binding and no hand-wired
        command reaches -- see the routine. *)
      procedure ApplyUnboundFieldHelp;
      procedure RunSearch(const aNeedle: string);
      procedure ActivateSearchHit(const aIndex: integer);
      procedure HideSearchResults;
      function SectionPanelFor(const aControl: TWinControl): TControl;
      function NavItemForTag(const aTag: NativeInt): TTreeNode;

      { Deep link: "open Preferences AT this setting."  ControlForCommand maps a
        legacy Ctrl-J command spelling to the control that edits it;
        FocusControlOnItsSection is the two-step (select the nav item, focus the
        control) that a search hit already performed inline. }
      { Open AT a page.  ControlForCommand deep-links to one CONTROL; this
        selects a whole section, which is what a menu item naming a page wants
        -- Settings > Colors should land on Colors, not on wherever Preferences
        was last left (NY4I, 2026-08-21). }
      function  SelectPage(const aTag: NativeInt): boolean;
      (* Selects one logger's row in the External Logger page's grid (the
         standalone External loggers window opens Preferences here). A row this
         copy does not hold is ignored: the page just shows its list. *)
      procedure SelectExternalLogger(const aId: string);

      function  ControlForCommand(const aCommand: string): TWinControl;
      procedure FocusControlOnItsSection(const aControl: TWinControl);
      procedure FocusTimerTick(Sender: TObject);
      procedure ScrollControlIntoView(const aControl: TControl);

      { SAY WHICH ROW WAS FOUND.  Scrolling to a hit and focusing it is enough
        for an edit box -- the caret is the indicator -- but a drop-down or a
        read-only row lands with nothing to look at, on a page of forty rows
        that all look alike (NY4I, 2026-08-21, on AUTO SEND CHARACTER COUNT).
        The row's CAPTION is marked rather than the control, because that is the
        one part every row shape has. }
      procedure HighlightSearchedRow(const aControl: TWinControl);
      procedure ClearSearchHighlight(const aRoot: TWinControl);

      { GENERATED SECTIONS -- the Ctrl-J replacement.

        One panel built at run time per key prefix, a label and a control per
        registered setting.  This is how 152 settings get a home without 152
        controls in the designer, and it is what makes regrouping them later a
        rename rather than a week in the form editor.

        Ctrl-J was itself a generic renderer -- a ListView over CFGCA -- so this
        is that idea moved into Preferences, with sections and search instead of
        one flat alphabetical list. }
      procedure BuildGeneratedSections;

      (* THE DIGITAL ENGINE ROW (issue 460).  A generated row's control is
        rebuilt on every reload, so it is found through its binding each time
        (BoundControl), never kept.  WireDigitalEngineRow gives the rebuilt
        engine combo GeneratedDigitalEngineChange, which marks the form dirty itself
        (it replaces the MarkDirty HookDirtyMarker gave it) and greys the
        fldigi address and port unless FLDIGI is chosen
        (ShowDigitalEngineEnables, also asked after the bindings load). *)
      function BoundControl(const aKey: string): TWinControl;
      procedure WireDigitalEngineRow;
      procedure GeneratedDigitalEngineChange(Sender: TObject);
      procedure ShowDigitalEngineEnables;

      { THE COLORS PAGE.  Not a BuildGeneratedSection: those are driven by
        setting-key prefixes, and the main-window colors are not settings at
        all -- CheckCommand matches them by PREFIX against TWindows[..].mweName,
        so no CFGCA row exists for any of them.  The rows are generated from
        TWindows itself, which is the only list there is. }
      function  BuildColorsSection: integer;
      procedure ColorGridSelectEditor(Sender: TObject; aCol, aRow: integer;
                                      var Editor: TWinControl);
      procedure ColorGridPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                       aState: TGridDrawState);
      procedure SizeColorColumns;
      procedure ColorGridHeaderSized(Sender: TObject; IsColumn: boolean;
                                     Index: integer);
      { AnsiString EXPLICITLY, and the compiler is what says so: TSetEditEvent
        is declared in the LCL, which is compiled with 8-bit strings, while
        `string` in this unit is UnicodeString (tr4w.inc). A method assigned to
        an event has to match its signature exactly. }
      procedure ColorGridSetEditText(Sender: TObject; aCol, aRow: integer;
                                     const aValue: AnsiString);
      procedure ColorGridEditingDone(Sender: TObject);
      procedure LoadColorRows;
      procedure SaveColorRows;
      function ColorRowText(const aRow: integer): string;
      procedure NoteColorsInForce;
      function  BuildGeneratedSection(const aTag: NativeInt; const aHeading: string;
                                      const aPrefixes: array of string): integer;
      function  BuildPlacedSection(const aTag: NativeInt; const aHeading: string): integer;
      function  NewGeneratedPage(const aTag: NativeInt; const aHeading: string): TScrollBox;
      function  AddGeneratedRows(const aParent: TWinControl; const aKeyPrefix: string;
                                 var aY: integer): integer;
      function  AddPlacedRows(const aParent: TWinControl; const aPageTag: NativeInt;
                              var aY: integer): integer;
      function  AddSettingRows(const aParent: TWinControl;
                               const aSettings: array of TSettingBase;
                               var aY: integer): integer;
      function  BuildPlacedBlock(const aParent: TWinControl; const aBelow: TControl;
                                 const aPageTag: NativeInt;
                                 out aHost: TPanel): integer;
      procedure MakeDesignedPagesScroll;
      function  NewGeneratedBlock(const aParent: TWinControl; const aBelow: TControl;
                                  const aHeading: string; out aY: integer): TPanel;
      procedure CheckEveryInventoriedSettingHasOneEditor;
      procedure AddGroupHeading(const aParent: TWinControl; const aCaption: string;
                                var aY: integer);
      procedure AddBandPlanRow(const aHost: TPanel);
      // The OnClick of the "Edit..." button a ctFreqList row gets instead of a
      // dead text box. One handler for both such rows, because there is one
      // editor and it edits the whole band plan -- there is nothing to branch
      // on, so this is not the branch-on-Sender the house rule forbids.
      procedure GeneratedBandPlanClick(Sender: TObject);
      procedure AddSpecialCallsEditor(const aParent: TWinControl; var aY: integer);
      procedure AddCabrilloDefaultRows(const aParent: TWinControl; var aY: integer);
      procedure SaveCabrilloDefaults;
      procedure LoadSpecialCallRows(const aSelect: string = '');
      procedure FillSpecialCallBoxes(const aCall, aNote: string);
      procedure SpecialCallBoxChanged(Sender: TObject);
      (* The list changed by any door, this page's included. *)
      procedure SpecialCallsChanged(Sender: TObject);
      function  SpecialCallBoxesAreUntouched: boolean;
      function  KeepTypedSpecialCall: boolean;
      function  SpecialCallTypedIsStored: boolean;
      procedure SpecialCallRowChosen(Sender: TObject);
      procedure SpecialCallRowSelected(Sender: TObject; aCol, aRow: integer);
      procedure SpecialCallKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure SpecialCallAddClick(Sender: TObject);
      procedure SpecialCallRemoveClick(Sender: TObject);
      (* A Browse button beside a generated file row, when the row's key is
        one that has one (FileBrowseHandlerFor); one handler per row. *)
      procedure AddFileBrowseButton(const aParent: TWinControl; const aEdit: TEdit;
                                    const aSetting: TSettingBase);
      function  FileBrowseHandlerFor(const aKey: string): TNotifyEvent;
      procedure GeneratedCallHistoryBrowseClick(Sender: TObject);
      procedure GeneratedInitialExchangeBrowseClick(Sender: TObject);
      procedure TrackGeneratedRoot(const aControl: TControl);
      { A control backed by the STORE rather than by a CFGCA command. It has no
        legacy command name, so it is registered under its own caption and is
        findable by search but never by ShowPreferencesForCommand -- which is
        correct: there is no command to open it AT. }
      procedure AddStoreBackedToSearchIndex(var aN: integer;
                                            const aControl: TWinControl;
                                            const aCaption: string = '';
                                            const aKeywords: string = '');
      procedure AddHandWiredToSearchIndex(var aN: integer; const aCommand: string;
                                          const aControl: TWinControl);
      procedure ShowBusyCursor;
      procedure RestoreCursor;
      (* THE RESULT LIST. A left click on a row activates it (OnMouseUp, NOT
        OnClick: TCustomGrid.SetRow raises Click, so moving Row from the box
        would activate). The Where column is greyed by OnPrepareCanvas. A
        click on the tree or on a page closes the list. *)
      procedure SearchGridMouseUp(Sender: TObject; Button: TMouseButton;
                                  Shift: TShiftState; X, Y: integer);
      procedure SearchGridPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                        aState: TGridDrawState);
      procedure SearchPageMouseDown(Sender: TObject; Button: TMouseButton;
                                    Shift: TShiftState; X, Y: integer);
      procedure SearchGridExit(Sender: TObject);
      (* The overlay's size for the rows it holds, the footer's text, and
        FSearchFitRows. *)
      procedure LayOutSearchOverlay;
      (* Move the highlighted row by aDelta, kept inside the list. *)
      procedure MoveSearchRow(const aDelta: integer);
      (* Where a page is: its navigation path, parent first, '' for none. *)
      function SectionPathOf(const aTag: NativeInt): string;
      (* One index call that produced no row: logged at Warn, kept for the
        test (SearchIndexFaults). *)
      procedure NoteSearchIndexFault(const aControl: TControl; const aWhy: string);
      { Visitors. Each is a method because each needs Self anyway -- one to reach
        the form's helpers, one to record what it found. }
      procedure LoadHardwarePanel;
      procedure LoadHeadphones;
      procedure SaveHeadphones;
      procedure SaveHardwarePanel;
      (* What the headphone controls show, as one text to compare. *)
      function  HeadphonesShown: string;
      { ONE parallel-port picker, used by all four. They differ only in which
        command they carry, and four copies of the detection-and-collapse rules
        would drift the first time one of them was corrected. }
      procedure BuildNavTree;
      procedure FitNavWidth;
      procedure NoteRadiosNavItem(item: TTreeNode);
      procedure ApplyChevrons;

      function  KeyerIdForOutput(const aOutput: string): string;
      function  RadioNameForId(const aId: string): string;
      procedure FillRadioNameCombo(const aCombo: TSearchBox;
                                   const aSelected, aUsedByOtherSlot,
                                   aOtherSlotLabel: string);
      procedure FillCWOutputCombo(const aCombo: TSearchBox;
                                  const aSelected, aRadioId: string);
      procedure CaptureProfileFields;
      (* The libraries are fit to be saved; else why not. Writes nothing. *)
      function  StoreReadyToSave(out aError: string): boolean;
      (* THE HAND-WIRED PAGES INTO THE RUNNING PROGRAM, on Save and at no other
        time (issue 529). False when the Station page was not accepted. *)
      function  ApplyEditedPages: boolean;

      // WHERE THE WORK LIVES.  Each is called by more than one control's
      // handler -- Edit and a double-click, slot 1 and slot 2 -- so it takes
      // what it operates on as an argument instead of asking who called it.
      procedure EditSelectedRadio;
      procedure EditRadioInSlot(aSlot: integer);
      procedure EditSelectedKeyer;
      procedure SlotRadioChanged(const aThisCombo, aOtherCombo, aThisCWCombo: TSearchBox);

      // --- UDP section --------------------------------------------------------
      procedure RefreshUDPList;
      function  UDPRowText(const aDestination: TUDPDestination): string;
      function  SelectedUDPDestination: TUDPDestination;
      procedure EditSelectedUDPDestination;
      procedure UDPEditorDone(const aAccepted: boolean);
      procedure CaptureUDPFields;

      procedure EditorDone(const aAccepted: boolean);
      function ApplyNow(const aActivate: boolean): boolean;
      (* ApplyNow(False), shaped for MayCloseWithChanges. *)
      function SaveBeforeClosing: boolean;
      (* AN EDITOR ALREADY SHOWING IS NOT RELOADED UNDER THE OPERATOR: it is
        closed the way its Cancel closes it, which asks when it holds changes.
        False (and the editor brought to the front) when it stayed open. *)
      function ReleaseShowingEditor(const aEditor: TCustomForm): boolean;
      procedure KeepAbovePreferences(const aEditor: TCustomForm);
      (* Preferences and its open editors, in the order they were. *)
      procedure BringToFrontWithEditors;
   private
      (* Filled by CheckEveryInventoriedSettingHasOneEditor: each key with no
        editor or with two, one per line; '' when none is faulty. *)
      FEditorFaults: string;
      FEditorsChecked: integer;
      (* A HEADING'S OVERVIEW: one link per child page, under lblPlaceholder,
        for a parent node that has no panel of its own.  Created on first
        use; Tag NAV_NONE keeps it out of tvNavChange's panel rotation. *)
      FParentOverview: TPanel;
      procedure ShowParentOverview(const aNode: TTreeNode);
      procedure OverviewLinkClick(Sender: TObject);
      (* What the radio editor's Discover shows beside an address it found. *)
      function DescribeRadioAddress(const aAddress: string): string;
   public
      (* A setting on some page was changed and not saved. *)
      property HasEdits: boolean read FDirty;
      (* The Colours grid with or without its In Dark column, filled again. The
        page asks for it where the program can draw dark; a test, anywhere. *)
      procedure ShowInDarkSample(const aShown: boolean);
      property ColorGrid: TStringGrid read FColorGrid;
      (* What Cancel, Escape and the X do once the operator has said no to
        saving. Public for the tests. *)
      procedure DiscardChanges;
      constructor Create(AOwner: TComponent); override;
      destructor Destroy; override;
      procedure AfterConstruction; override;
      (* The scroll box a designed page's controls sit in, or the page itself
        when it has none. Public so uTestPrefsPlacement can ask where a
        designed control now lives. *)
      function  PageHost(const aPage: TWinControl): TWinControl;
      (* Tab reached a control below or above what the page shows. *)
      procedure ActiveControlMoved(Sender: TObject; LastControl: TControl);
      (* What the last page build found wrong (issue 235): every More settings
        or placed setting that has no editor, or more than one.  Read by
        uTestPrefsPlacement on a really built form. *)
      property EditorFaults: string read FEditorFaults;
      (* How many settings that check counted -- 0 means it never ran, which
        would make an empty EditorFaults meaningless. *)
      property EditorsChecked: integer read FEditorsChecked;
      (* The overview a panel-less heading shows; nil until one was shown.
        Read by uTestPrefsPlacement. *)
      property ParentOverview: TPanel read FParentOverview;
      (* The 0-based row of the result list that lands on aControl after
        aNeedle is typed into the search box -- the same search, over the same
        index, filling the same grid -- or -1 when it is not listed. The grid
        holds EVERY hit (uPrefsSearch's Rank is uncapped), so -1 means not
        found at all. *)
      function SearchRowOf(const aNeedle: string; const aControl: TWinControl): integer;
      (* True when that row is among the first SearchFitRows -- on screen
        without scrolling. Read by uTestPrefsPlacement (issue 264). *)
      function SearchFinds(const aNeedle: string; const aControl: TWinControl): boolean;
      (* How many rows the result list shows without scrolling at this form's
        height (at least 1); set by every search. *)
      property SearchFitRows: integer read FSearchFitRows;
      (* The search index, built if it was not: its rows and each call that
        produced none. For uTestPrefsPlacement. *)
      function SearchIndexCount: integer;
      function SearchIndexEntry(const aIndex: integer): TPrefsSearchEntry;
      function SearchIndexFaults: string;
      (* What the page LOADED for aCommand -- the snapshot ApplyIfChanged
        compares against. False when the page took no snapshot of it, which
        means a save writes it whatever the operator did. Read by
        uTestPrefsPlacement (issue 319: the Station rows had none). *)
      function LoadedCommandValue(const aCommand: string; out aValue: string): boolean;
   end;

const
   // The Tag each nav item carries, set in the Object Inspector.  Tag rather
   // than caption text, so the nav survives translation, and rather than
   // position, so reordering the list in the designer cannot silently remap the
   // sections.  THE NUMBER IS THE IDENTITY: it must not be renumbered to match a
   // new display order.
   //
   // Only Hardware has a panel today.  Every other section deliberately shows
   // the placeholder -- they are in the nav to say what this window is GOING to
   // be, so nobody has to guess whether Preferences is meant to grow.
   // NUMBERED FROM 1, and that is load-bearing rather than taste.  A section's
   // PANEL carries the same Tag as its nav item, which is what lets
   // tvNavChange match them with no case statement and no table -- but Tag
   // defaults to 0 on every control ever dropped on this form.  Starting at 1
   // means 0 reads as "not a section panel", so an untagged control cannot
   // accidentally claim a section.
   NAV_NONE              = 0;
   NAV_STATION           = 1;
   NAV_HARDWARE          = 2;
   NAV_CLUSTER           = 3;
   NAV_SCP               = 4;
   NAV_UDPBROADCAST      = 5;
   NAV_NETWORK           = 6;
   NAV_APPEARANCE        = 7;
   NAV_LOGGING           = 8;
   NAV_BACKUP            = 9;
   NAV_CONTEST           = 10;
   NAV_CW                = 11;
   NAV_WEBSERVER         = 12;
   NAV_EXTERNALSOFTWARE  = 13;
   NAV_ADVANCED          = 14;

   // APPENDED, NOT RENUMBERED.  The tags are stamped into the .fmx resource;
   // renumbering would mean re-editing every nav item and every panel in the
   // designer, and a single missed pair is a section that silently stops
   // opening.  Order in the tree is a designer concern and is independent of
   // these numbers.
   NAV_TCISERVER         = 15;   // its own leaf: a service TR4W offers, like Web Server

   // Children of External Software.  Nav entries only for now -- a section with
   // no panel shows the placeholder, which Lint-FormTags deliberately allows.
   // They exist so the HIERARCHY is settled before panels are written against
   // it: splitting one flat panel into four later is the throwaway work worth
   // avoiding (NY4I).
   NAV_WSJTX             = 16;
   NAV_EXTERNALLOGGER    = 17;
   NAV_DXLAB             = 18;
   NAV_MMTTY             = 19;

   // Band map is its OWN section, not part of DX Cluster.  NY4I: "a band map
   // strictly speaking can be used without a dx cluster" -- it also holds spots
   // the operator makes by hand and whatever the second radio hears, so filing
   // it under the cluster would say something untrue about when it works.
   NAV_BANDMAP           = 20;

   // A PARENT for the things that are about operating rather than about
   // hardware or files (NY4I).  It has no panel of its own -- selecting it
   // shows the placeholder, the same as External Software -- because it is a
   // grouping, and inventing a page for it would mean inventing content.
   // Band Map is its first leaf; SCP, Contest and CW Settings are the obvious
   // candidates to join it once NY4I says so.
   NAV_OPERATING         = 21;

   // Pixels a child is indented under its parent.  Stated rather than taken
   // from the style -- see ApplyChevrons for why that is not optional.
   NAV_CHILD_INDENT      = 20;

   // Hardware became a PARENT (NY4I): the radio library moved to a Radios leaf
   // beside a new Rotators one.  The Hardware panel itself was simply retagged
   // -- 272 lines of designed layout that did not have to move, which is what
   // tag dispatch buys.
   NAV_RADIOS            = 26;
   NAV_ROTATORS          = 27;
   (* Hardware > Antennas: each antenna's bands, offset and beamwidth, and
     which rotators turn it.  A designed panel, layAntennas. *)
   NAV_ANTENNAS          = 49;

   (* The page that was Operating > CW.  Since issue 235 it is a child of CW
     Settings ("While operating"): NY4I, "I don't see a reason to have CW in
     multiple places".  Same panel, same Tag; only its nav entry moved. *)
   NAV_OPERATINGCW       = 23;

   (* Named for the placement table, which puts rows on these designed pages.
     The tree still sets them as literals in BuildNavTree. *)
   NAV_BANDS             = 24;
   NAV_TWORADIO          = 25;
   NAV_AUDIO             = 29;

   // 28 and 29 are layPaddlePTT and layAudio, which carry literal Tags in the
   // .lfm rather than these constants.
   //
   (* 30 WAS "More settings", the holding page for the settings that left
     Ctrl-J.  It emptied and was REMOVED by issue 235: every one of them has a
     task page now, through TPrefsPlacements.  The number is left unused, so
     an old reference to it opens nothing rather than the wrong page. *)

   // Colors. A page of its own under Appearance rather than a block on it:
   // fifty elements with two drop-downs each is a hundred controls, and the
   // designed panel has room for a small block and no more.
   NAV_COLORS            = 31;

   (* GENERATED LEAVES that give a More settings row its task home (issue 235).
     No designed panel: BuildGeneratedSections builds each page from the
     placements that name its tag. *)
   NAV_MESSAGES          = 32;   // Operating > Messages
   NAV_CWCHARACTERS      = 33;   // CW Settings > Speed and characters
   NAV_PRINTEDLOG        = 34;   // Contest > Printed log
   NAV_ENTRY             = 35;   // Operating > Entry and dupe checking
   NAV_LOGDISPLAY        = 36;   // Appearance > Log display
   NAV_FILES             = 37;   // Files and updates
   NAV_BANDMAPWINDOW     = 38;   // Operating > Band Map > Window and tuning
   NAV_CLUSTERSPOTS      = 39;   // DX Cluster > Spots and console

   (* THE CONTEST LEAVES: the Contest page was one long list, so NY4I had it
     split by topic.  Generated pages like the ones above; the Contest page
     keeps whatever 'contest.' setting no placement takes. *)
   NAV_CONTESTQTC        = 40;   // Contest > QTC
   NAV_CONTESTQSO        = 41;   // Contest > QSO settings
   NAV_CONTESTQUICKQSL   = 42;   // Contest > Quick QSL
   NAV_CONTESTMODES      = 43;   // Contest > Modes
   NAV_CONTESTINITIALEX  = 44;   // Contest > Initial exchange
   NAV_CONTESTMULTS      = 45;   // Contest > Multiplier data
   NAV_CONTESTCABRILLO   = 46;   // Contest > Cabrillo headings
   NAV_CONTESTRULES      = 47;   // Contest > Contest rules

   (* Hardware > CW keyers: the WinKeyer / YCCC keying-device library, which
     was the top of the CW Settings page until issue 264 (NY4I: a new operator
     takes a WinKeyer to be hardware).  A designed panel, layKeyers. *)
   NAV_KEYERS            = 48;

   (* DX Cluster > Special calls (NY4I, 2026-12-21: he looked for the list
     under DX Cluster and could not find it).  A generated page: the list
     editor, then the placed bonus-station switch.  49 is NAV_ANTENNAS. *)
   NAV_SPECIALCALLS      = 50;

   (* Hardware > SO2R box (NY4I, 2026-12-29): the YCCC box. A designed panel. *)
   NAV_SO2RBOX           = 51;

   (* THE INVENTORY THE OLD MORE SETTINGS PAGE WAS BUILT FROM.  No page is
     built from these prefixes any more: every registered setting carrying one
     MUST be placed by TPrefsPlacements, and a setting that is not has no
     editor at all -- CheckEveryInventoriedSettingHasOneEditor logs it and
     uTestPrefsPlacement fails.  'voice.ctrlj.' was never carried by any
     setting (NY4I: no empty Voice page). *)
   PREFS_HOLDING_PREFIXES: array[0..7] of string = (
      'operating.ctrlj.', 'cw.ctrlj.', 'appearance.ctrlj.', 'hardware.ctrlj.',
      'files.ctrlj.', 'bandmap.ctrlj.', 'network.ctrlj.', 'cluster.ctrlj.');

   (* THE COLOURS GRID'S COLUMNS, in the interface so the unit tests can build
     the same grid on a bare TStringGrid (the one test that constructs
     TPrefsForm, uTestPrefsPlacement, only counts its editors). *)
   COLORS_COL_ELEMENT = 0;
   COLORS_COL_FG      = 1;
   COLORS_COL_BG      = 2;
   (* A LIVE PREVIEW, asked for by NY4I: "Is it possible to arrange this dialog
     to show in the table a sample of the text and background?" Two colour NAMES
     side by side do not answer "is that readable" -- LIGHT GRAY on WHITE reads
     fine as words and is nearly invisible on screen. *)
   COLORS_COL_SAMPLE  = 3;
   (* MACOS AND LINUX (issue 408): the same row as Dark shows it, whatever the
     program is drawing now. Sample is how Light shows it. *)
   COLORS_COL_IN_DARK = 4;

   (* THE NAME AND TOKENS the grid's dragged widths are kept under in the
     'columns' section of settings\tr4w.json (issue 234). On disk, so never
     renamed; neither an index nor a caption, so a translated header or a
     reordered column cannot move a width onto the wrong column. Sample has
     none: it is the FILL column, and AutoFillColumns owns its width, so a
     saved one would fight the fill (a 'Sample' width an earlier build saved
     is simply never read).

     With the In Dark column that one is last and fills, and Sample's width is
     kept under a token of its own. *)
   COLORS_GRID_COLUMNS_NAME = 'Colors';
   COLORS_COLUMN_TOKENS: array[COLORS_COL_ELEMENT .. COLORS_COL_SAMPLE] of string =
      ('Element', 'Text', 'Background', '');
   COLORS_COLUMN_TOKENS_IN_DARK: array[COLORS_COL_ELEMENT .. COLORS_COL_IN_DARK] of string =
      ('Element', 'Text', 'Background', 'LightSample', '');

(* The Colours grid's columns, their headers, and which ones edit. aInDark: with
  the In Dark column, which the page has where the program can draw dark
  (CanDrawDark). *)
procedure AddColorsGridColumns(const aGrid: TStringGrid; const aInDark: boolean);

(* Fit the Colours grid's columns to their content, lay the widths the operator
  dragged over that, and let the last one take the rest of the row. Once the rows
  are loaded; TPrefsForm.SizeColorColumns says why only once. *)
procedure SizeColorsGridColumns(const aGrid: TStringGrid);

(* Mark the width of a column the operator dragged. *)
procedure KeepColorsGridColumn(const aGrid: TStringGrid; const aCol: integer);

(* HOW A ROW OF THE COLOURS GRID LOOKS with these two colors: what the window it
  belongs to draws with them, light or dark. aName is the row's name in the
  "colors" section. False: a name or a color this build does not know. *)
function ColorsRowLook(const aName, aFore, aBack: string; const aDark: boolean;
                       out aDrawnBack, aDrawnFore: Graphics.TColor): boolean;


// Opens Preferences, creating it on first use.  Called from the PREF
// call-window command.
procedure ShowPreferences;

(* Is there anything in Preferences that Save would store? *)
function PreferencesHasUnsavedWork: boolean;

(* WHETHER PREFERENCES IS ON SCREEN.  The setup wizard asks before it opens:
  both edit the same libraries, each from its own copy, and the second to save
  would overwrite the first. *)
function PreferencesIsShowing: boolean;

(* RAISE PREFERENCES, IF IT IS OPEN -- else nothing. uMainForm's activation
  raiser calls this (NY4I, 2026-12-18): coming back to TR4W from another
  program always raised the main window on top of every other TR4W window,
  Preferences included; an operator who had Settings on top when they
  switched away wants it on top again, not covered by the main window. *)
procedure BringPreferencesToFront;

(* THE CONTEST VALUES WINDOW SAVED (plan risk 3): an open, untouched
  Preferences shows the Station page's values again -- the same reload its
  opening does. A page with unsaved edits is left as the operator left it.
  Nothing when Preferences was never opened. *)
procedure ReloadPreferencesStationPage;

(* THE QUESTION ASKED WHEN A PROFILE'S PORTS COLLIDE, and its answer: True when
  the operator says go ahead anyway.  Advisory, not fatal -- some collisions
  are legitimate on a shared cable -- so the operator decides.  ONE definition
  for Activate and the setup wizard.  NO is the default, the marker sitting
  last so it applies to mrNo: a reflexive Enter must not put a profile whose
  ports collide on the air. *)
function ConfirmPortConflicts(const aConflicts: string): boolean;

(* SOMETHING ELSE HAS JUST WRITTEN settings\tr4w.json -- the setup wizard.
  A HIDDEN Preferences keeps its copy of the libraries between openings, so it
  re-reads them here; otherwise its next save would put back what it held and
  delete what the wizard added.  Hidden means clean: closing with unsaved
  changes asks first.  Nothing to do when Preferences was never opened. *)
procedure PreferencesReloadAfterExternalSave;

(* THE PUBLIC DX CLUSTER DIRECTORY (TRCLUSTER.DAT) into aInto, one host:port
  per line, blanks and comment lines skipped.  False when the file is not
  there, which is logged with the path that was tried.  Shared by Preferences'
  server picker and the setup wizard's. *)
function LoadClusterDirectory(const aInto: TStrings): boolean;

(* THE ROTATOR TYPES, from the registry, into aCombo: each row shows the
  display name and CARRIES the registry id (AddComboItem's tag), so a row is
  read back with SelectedTag and chosen with SelectByTag -- never by index.
  Shared by Preferences' Rotators page and the setup wizard's (issue 334). *)
procedure FillRotatorTypeCombo(const aCombo: TSearchBox);

// Opens Preferences AT a specific setting: the section that owns aCommand is
// selected and the control that edits it is focused, so the operator lands on
// the field rather than on a page to go hunting through.
//
// aCommand is the legacy Ctrl-J spelling ('MY GRID', 'COMPUTER ID'), which is
// what the rest of TR4W already uses to name a setting -- see CFGCA in uCFG.
//
// RETURNS FALSE IF THE COMMAND IS NOT ON ANY PANEL, and the form is then left
// showing whatever it showed before.  The caller MUST handle that rather than
// assume: guessing wrong here is what the Ctrl-J path used to do, silently
// selecting row 0 when it could not find the command (uOption.pas).
function ShowPreferencesForCommand(const aCommand: string): boolean;

// Open Preferences AT a section, by its nav tag (the NAV_* constants).
function ShowPreferencesAtPage(const aTag: NativeInt): boolean;

// Open Preferences AT the External Logger page with logger aLoggerId selected
// ('' selects nothing): the standalone External loggers window's Edit / add
// button. The editor itself is the grid's -- double-click the row, or Add.
function ShowPreferencesAtExternalLogger(const aLoggerId: string): boolean;

(* Open Preferences at the Radios page, with the editor open on the radio that
  is Radio aSlot (1 or 2) of the active profile. No radio there: the page
  alone. *)
function ShowPreferencesAtRadioSlot(aSlot: integer): boolean;

(* THE ONE PLACEMENT TABLE (see TPrefsPlacements).  Built on first use and
  freed at finalization; Preferences and the tests read it on the main thread
  only. *)
function PrefsPlacements: TPrefsPlacements;

(* True when aKey belongs to the inventory More settings was built from --
  it starts with one of PREFS_HOLDING_PREFIXES. *)
function IsHoldingPageKey(const aKey: string): boolean;

(* The Name of the placed block BuildPlacedBlock hangs in aParent (a page's
  scroll box). One rule, read by uTestPrefsLayout to find the block. *)
function PlacedBlockName(const aParent: TWinControl): string;

implementation

{$R *.lfm}

uses
   uYCCCSO2R,      (* the headphones of the YCCC box *)
   StrUtils,             // IfThen
   Math,                 // Max -- clamping the scroll position
   uContestValuesForm,   // ShowContestValues -- the Station page's button
   uSpecialCalls,        // TSpecialCallProblem -- the special calls list editor
   uSpecialCallStatus,   // SpecialCallList, PutSpecialCall, RemoveSpecialCall, the observer
   uTelnetForm,          // TelnetConsoleRepaint -- a colour change reaches lines on screen
   uSpots,               // SpotsList.RequestRepaint -- a list change repaints the map
   uBackupCopyService,   (* BackupCopyRecheck -- every save retests the destination *)
   uLCLTranslate,
   uPlatformProcess,  // ProgramFileDialogFilter -- the Digital program Browse button
{$IFDEF WINDOWS}
   Windows,   // SetCursor / LoadCursor / IDC_* -- see ShowBusyCursor below
{$ENDIF}
   IniFiles,
   Generics.Collections,
   Generics.Defaults,
   Dialogs,
   uTR4WConfigFile,
   uCbrSum,             (* the Cabrillo header's tags and their lists *)
   uCabrilloHeader,     (* InvalidateCabrilloHeader *)
   uRadioConfigApply,
   uRadioRegistry,
   uTelnet,     // TelnetRefreshClusterList -- the cluster window's drop-down
   uUDPBroadcaster,   // TestDestination, and Configure once the settings are saved
   uN1MMLogListener,  // N1MMLogListenerApply, when the settings are saved
   uStationZones,     // the station's CQ and ITU zones, for the two boxes
   uTCIServer,        // started/stopped when the check box is saved
   uFileText,          // FileTextExists -- System.IOUtils is Delphi-only
   LCLIntf,     // OpenDocument -- open the log in the operator's editor
   uCFG,        // CFGCommandValueAsString / SetCFGCommandValue -- Station edits CFGCA rows
   uSettingsLegacy,      // ActiveStoreProvider -- graduated settings write to OUR store
   uAppPaths,             // DataFilePath -- shipped read-only data
   uEmbeddedTranslations, // ActiveUILanguage -- which help catalogue to load
   uSettingsDeclarations, // DeclareAllSettings
   ComPortEnumerator,   // the real serial ports, same source as the radio editor
   uPortAddress,        (* ShownDeviceName *)
   uRotatorControl,     // rebuild the live rotators when the library is saved
   uRotatorRegistry,    // rotator type list and transport capabilities
   uRotatorBase,        // TRotatorTransport
   uCallSignRoutines,   // IsAGoodCall -- the MY CALL sanity check
   uBandPlanForm,       // ShowBandPlan -- the two ctFreqList rows' Edit button.
                        // Direct, not via uBMCF: that unit is the seam for the
                        // Win32 caller (uOption) and drags VC/TF/Tree/LogWind
                        // in with it; an LCL form calls the LCL form.
   uExternalLoggerBase, // ExternalLoggerTypeSA -- the logger-program list
   MainUnit, uWSJTX, uAppLogger,    // logger, and `appender` for the log file's real path
   uExternalLoggerConfig, uPasswordReveal, uLogStore,
   uExternalLoggerFactory, // ApplyExternalLoggerConfiguration (issue 233)
   uDrawingDark,        (* WatchDrawingDark, QuietText, CanDrawDark *)
   uDrawnColors,        (* RoleColor, ElementPairAs, FunctionKeyPairAs -- issue 408 *)
   uFunctionKeyColors,
   uMacAppearance,      // MacAppearanceOffered -- the row is macOS's
   uAppStrings,         (* SBackupDestinationDialogTitle -- the folder chooser *)
   uSettingsCaptions,   (* RS_OPERATING_CTRLJ_FREQUENCYPOLLRATE -- the radio
                           editor's poll rate label, a search word (issue 485) *)
   uHTTPDownload,      (* IsPlainHttpUrl -- the HamScore URL's plain-http note *)
   uUrlTestButton,      (* TUrlTester -- the Test buttons beside the scoring URLs *)
   uCallHistory,        (* CallHistoryNameToStore -- the call history file's Browse *)
   LogDupe,             (* ContestCallHistoryFileName -- that box's hint *)
   uLicenseYearChange,  (* issue 300 -- what a Station-page year edit does to the contest *)
   (* uStationFactChange is in the INTERFACE uses now -- FStationShown. *)
   uStationFactRecord,  (* StationFactCaption, TStationFactCorrections *)
   uContestBase,        (* ContestReceivedYearKind -- does the open contest send the year *)
   uContestRegistry,    (* ContestIdentity -- the open contest *)
   uContestFactory,     (* SessionZoneTextSent -- the year the open contest sends;
                           CurrentStation -- the calendar year it is read against *)
   PostUnit,            (* Contest -- the open contest's handle *)
   uListOrder,          (* the order the radios, profiles and cluster servers are shown in *)
   VC;        // TR4W_TCI_DEBUG (the log-level names moved to uSettingsModel)

var
   gPrefsForm: TPrefsForm = nil;
   gPlacements: TPrefsPlacements = nil;
   GHelpMissingLogged: boolean = False;   // the "no help catalogue" warning, once

const
   (* THE GENERATED ROW GEOMETRY, 96-dpi pixels -- shared by every generated
     page and block, and by the band plan's Edit... row. *)
   GENERATED_ROW_H          = 30;
   GENERATED_LABEL_W        = 300;
   GENERATED_CTRL_X         = 330;
   GENERATED_CTRL_W         = 280;
   GENERATED_PAGE_FIRST_ROW = 64;    // below a generated page's two-line heading

{ ------------------------------------------------------------ placements --- }

function TPrefsPlacements.IndexOf(const aKey: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to High(FKeys) do
      begin
      if UnicodeSameText(FKeys[i], aKey) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TPrefsPlacements.Place(const aKey: string; const aPageTag: NativeInt;
                                const aGroup: string): boolean;
var
   n: integer;
begin
   (* REFUSED, AND SAID SO.  Not raised: this runs while Preferences is being
     built, and a page that fails to open is worse than a row that stays where
     it was.  uTestPrefsPlacement fails a refused placement. *)
   Result := (aPageTag <> NAV_NONE) and (IndexOf(aKey) < 0);
   if not Result then
      begin
      Inc(FRefused);
      logger.Error('[Prefs] placement of "%s" on page %d refused: placed twice, or no page',
                   [aKey, aPageTag]);
      Exit;
      end;

   n := Length(FKeys);
   SetLength(FKeys,   n + 1);
   SetLength(FPages,  n + 1);
   SetLength(FGroups, n + 1);
   FKeys[n]   := aKey;
   FPages[n]  := aPageTag;
   FGroups[n] := aGroup;
end;

function TPrefsPlacements.PageOf(const aKey: string): NativeInt;
var
   i: integer;
begin
   Result := NAV_NONE;
   i := IndexOf(aKey);
   if i >= 0 then
      begin
      Result := FPages[i];
      end;
end;

function TPrefsPlacements.Count: integer;
begin
   Result := Length(FKeys);
end;

function TPrefsPlacements.Key(const aIndex: integer): string;
begin
   Result := FKeys[aIndex];
end;

function TPrefsPlacements.Page(const aIndex: integer): NativeInt;
begin
   Result := FPages[aIndex];
end;

function TPrefsPlacements.Group(const aIndex: integer): string;
begin
   Result := FGroups[aIndex];
end;

(* THE PLACEMENTS, IN DISPLAY ORDER WITHIN EACH PAGE (issue 235).

  Every setting that was on More settings is here, and More settings is gone:
  a PREFS_HOLDING_PREFIXES setting left out of this list has no editor at all,
  which uTestPrefsPlacement fails.  Each block cites why the setting is where it
  is -- NY4I's answers on the issue (2026-11-06), the proposal's table
  (docs/MORE_SETTINGS_REORGANIZATION_PROPOSAL.md), or, where the proposal's
  page does not exist or the help text says otherwise, what the help says the
  setting does.  A key not listed here goes where its key prefix puts it. *)
procedure DeclarePrefsPlacements(const aTable: TPrefsPlacements);
begin
   (* ------------------------------------------------------------ Operating *)

   (* Answer 2: DE ENABLE -- whether DE goes before your call in S&P -- is a
     message setting, on a new Operating > Messages leaf. *)
   aTable.Place('operating.ctrlj.deEnable',               NAV_MESSAGES);

   (* Operating > Bands (proposal).  The band and mode TR4W starts on, and
     the frequency memory; the band plan's Edit... button follows them --
     see BuildGeneratedSections. *)
   aTable.Place('operating.ctrlj.band',                   NAV_BANDS, SPrefsGroupBandsAndFrequencies);
   aTable.Place('operating.ctrlj.mode',                   NAV_BANDS, SPrefsGroupBandsAndFrequencies);
   aTable.Place('operating.ctrlj.frequencyMemoryEnable',  NAV_BANDS, SPrefsGroupBandsAndFrequencies);

   (* Operating > Entry and dupe checking (proposal's new leaf).  The
     proposal put the two time settings on "Logging > Time entry" and LOG
     FREQUENCY ENABLE on "Logging"; the Logging page here is TR4W's OWN
     diagnostic log, so they are entry settings and live with entry.  The
     proposal put CALLSIGN UPDATE ENABLE on Files: its help says it parses
     the Exchange window for a callsign, so it is typing.  COMPLETE CALLSIGN
     MASK fills the call window from a function key (help), so it is typing
     too, not log display. *)
   aTable.Place('operating.ctrlj.autoDisplayDupeQso',     NAV_ENTRY, SPrefsGroupDupeChecking);
   aTable.Place('operating.ctrlj.autoDupeEnableCq',       NAV_ENTRY, SPrefsGroupDupeChecking);
   aTable.Place('operating.ctrlj.autoDupeEnableSAndP',    NAV_ENTRY, SPrefsGroupDupeChecking);
   aTable.Place('operating.ctrlj.dupeSheetAutoReset',     NAV_ENTRY, SPrefsGroupDupeChecking);
   aTable.Place('operating.ctrlj.autoSPEnable',           NAV_ENTRY, SPrefsGroupSearchAndPounce);
   aTable.Place('operating.ctrlj.autoSPEnableSensitivity',NAV_ENTRY, SPrefsGroupSearchAndPounce);
   aTable.Place('appearance.ctrlj.insertMode',            NAV_ENTRY, SPrefsGroupTyping);
   aTable.Place('operating.ctrlj.shiftKeyEnable',         NAV_ENTRY, SPrefsGroupTyping);
   aTable.Place('files.ctrlj.callsignUpdateEnable',       NAV_ENTRY, SPrefsGroupTyping);
   aTable.Place('appearance.ctrlj.completeCallsignMask',  NAV_ENTRY, SPrefsGroupTyping);
   aTable.Place('operating.partialCallOnly',              NAV_ENTRY, SPrefsGroupTyping);
   aTable.Place('operating.ctrlj.logFrequencyEnable',     NAV_ENTRY, SPrefsGroupWhatIsLogged);
   (* Issue 180: ENFORCE VALID CALLSIGN decides whether a QSO is logged at
     all, so it sits with what a QSO records. *)
   aTable.Place('operating.enforceValidCallsign',         NAV_ENTRY, SPrefsGroupWhatIsLogged);
   aTable.Place('operating.ctrlj.autoTimeIncrement',      NAV_ENTRY, SPrefsGroupHandLog);
   aTable.Place('operating.ctrlj.incrementTimeEnable',    NAV_ENTRY, SPrefsGroupHandLog);

   (* Operating > Two Radio Mode.  The proposal put TUNE ALT-D ENABLE on
     Entry and dupe checking; its help says it fills calls from the band map
     while you tune the INACTIVE radio, for Alt-D -- an SO2R behaviour, on the
     page that already holds the other Alt-D settings. *)
   aTable.Place('cw.ctrlj.tuneAltDEnable',                NAV_TWORADIO, SPrefsGroupTuningOtherRadio);

   (* Answer 3: IE SWITCH limits the band map to spots matched to the initial
     exchange file and TRMASTER, so it goes with the band map. *)
   aTable.Place('operating.ctrlj.ieSwitch',               NAV_BANDMAP, SPrefsInitialExchangeFilterHeading);

   (* Operating > Band Map > Window and tuning.  The proposal put the four
     band map settings on the Band Map page, which has no room left; they
     describe its WINDOW, so they get a child leaf.  QZB RANDOM OFFSET ENABLE
     (proposal: Operating > CW) is the offset added when you tune to a CW
     SPOT, so it goes with the band map's tuning, not with CW sending. *)
   aTable.Place('bandmap.ctrlj.bandMapSize',              NAV_BANDMAPWINDOW, SPrefsGroupBandMapWindow);
   aTable.Place('bandmap.ctrlj.bandMapItemHeight',        NAV_BANDMAPWINDOW, SPrefsGroupBandMapWindow);
   aTable.Place('bandmap.ctrlj.bandMapItemWidth',         NAV_BANDMAPWINDOW, SPrefsGroupBandMapWindow);
   aTable.Place('bandmap.ctrlj.bandMapSplitMode',         NAV_BANDMAPWINDOW, SPrefsGroupBandMapWindow);
   aTable.Place('bandmap.workedMultLimit',                NAV_BANDMAPWINDOW, SPrefsGroupBandMapWindow);
   aTable.Place('operating.ctrlj.qzbRandomOffsetEnable',  NAV_BANDMAPWINDOW, SPrefsGroupSpotTuning);
   (* Issue 185: where the cursor goes after tuning to a spot. NY4I: "an
     option under BAND MAP"; the Band Map page itself has no room left. *)
   aTable.Place('bandmap.clickGoesToExchange',            NAV_BANDMAPWINDOW, SPrefsGroupSpotTuning);
   (* Special calls: the switch for a QSO party's bonus stations, under the
     list editor (TPrefsForm.AddSpecialCallsEditor) on the page of that name. *)
   aTable.Place('bandmap.specialCallBonusStations',       NAV_SPECIALCALLS);

   (* Issue 45: the N1MM log listener, a block under the WSJT-X / JTDX page's
     designed controls. *)
   aTable.Place('wsjtx.n1mmListenerEnabled',              NAV_WSJTX, SPrefsGroupN1MMListener);
   aTable.Place('wsjtx.n1mmListenAddress',                NAV_WSJTX, SPrefsGroupN1MMListener);

   (* Issue 575: where Play recording asks qsorder, under the UDP page's
     destinations -- the broadcast is what qsorder records from. *)
   aTable.Place('qsorder.port',                           NAV_UDPBROADCAST, SPrefsGroupQsorder);

   (* Appearance > Colors: the band map's colour roles (issue 59, NY4I
     2026-11-15), in a block under the main window's grid.
     ALERT COLOR first and with no group, so it sits above the band map's
     heading (2026-11-26, NY4I): it had no control anywhere in 5.x. In D7 it
     was the last row of the Colors window, one colour, not a pair, so it is
     a row here and not a grid line. *)
   aTable.Place('appearance.alertColor',                  NAV_COLORS);
   aTable.Place('bandmap.selectionColor',                NAV_COLORS, SPrefsGroupBandMapColors);
   aTable.Place('bandmap.dupeColor',                      NAV_COLORS, SPrefsGroupBandMapColors);
   aTable.Place('bandmap.multColor',                      NAV_COLORS, SPrefsGroupBandMapColors);
   (* NY4I, 2026-11-22: a colour option belongs with the colours, not on the page
     of the window that uses it. It colours the band map's M, the DX cluster
     window's line and the remaining-multipliers backup cell. *)
   aTable.Place('bandmap.workedMultColor',                NAV_COLORS, SPrefsGroupBandMapColors);
   aTable.Place('bandmap.activeBandColor',                NAV_COLORS, SPrefsGroupBandMapColors);
   aTable.Place('bandmap.otherBandColor',                 NAV_COLORS, SPrefsGroupBandMapColors);
   aTable.Place('bandmap.vfoMarkerColor',                 NAV_COLORS, SPrefsGroupBandMapColors);
   (* Special calls (2026-12-20): the colour of a listed station's call, in
     the band map's block; its list and the bonus-station switch are on
     DX Cluster > Special calls, whose note names the Colors page. One
     setting has one control, so the colour is not repeated there. *)
   aTable.Place('bandmap.specialCallColor',               NAV_COLORS, SPrefsGroupBandMapColors);

   (* ------------------------------------------------------ CW Settings *)

   (* Answer 1: CW lives in ONE place, under CW Settings.  Speed, the cut
     numbers, the two substitute characters, and the automatic sending. *)
   aTable.Place('cw.ctrlj.codeSpeed',                     NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.autoSendCharacterCount',        NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.startSendingNowKey',            NAV_CWCHARACTERS);
   (* AUTO CALL TERMINATE was a designed box on the Operating page.  It acts
     only on CW, and only with the two settings above, so the rule "CW in one
     place" brought it here; its box on Operating is gone. *)
   aTable.Place('operating.autoCallTerminate',            NAV_CWCHARACTERS);
   (* CW TIMING LOG, 2026-12-15: a measuring instrument for the CPU keyer,
     beside the other settings of the CW TR4W generates itself. *)
   aTable.Place('cw.timingLog',                           NAV_CWCHARACTERS);
   (* CW CT SPACING, 2026-12-17: the CPU keyer's word space, beside the
     other settings of the CW TR4W generates itself. *)
   aTable.Place('cw.ctSpacing',                           NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.shortIntegers',                 NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.short0',                        NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.short1',                        NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.short2',                        NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.short9',                        NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.questionMarkChar',              NAV_CWCHARACTERS);
   aTable.Place('cw.ctrlj.slashMarkChar',                 NAV_CWCHARACTERS);

   (* ---------------------------------------------------------- Hardware *)

   (* Answer 4: STEREO PIN HIGH is the YCCC box's stereo control -- hardware,
     beside the box's own checkbox. *)
   aTable.Place('hardware.ctrlj.stereoPinHigh',           NAV_SO2RBOX);

   (* ~~operating.ctrlj.frequencyPollRate~~ -- GONE FROM PREFERENCES (issue
     235 step 3). FREQUENCY POLL RATE is a field of each radio definition
     now, edited on the radio editor's Advanced tab. *)

   (* ----------------------------------------------------------- Station *)

   (* Station (proposal).  MAIN CALLSIGN is the station's own callsign,
     remembered across contests for the New Contest dialog -- NOT the call
     being operated, which a contest may override.  It is a DESIGNED row on
     the Station page since issue 278 (edtMainCallsign, bound in
     BuildBindings), so it is not placed here. *)

   (* --------------------------------------------------------------- SCP *)

   (* SCP > suggested-call controls (proposal). *)
   aTable.Place('operating.ctrlj.possibleCallMode',       NAV_SCP, SPrefsGroupSuggestedCalls);
   aTable.Place('operating.ctrlj.possibleCallAcceptKey',  NAV_SCP, SPrefsGroupSuggestedCalls);
   aTable.Place('operating.ctrlj.possibleCallLeftKey',    NAV_SCP, SPrefsGroupSuggestedCalls);
   aTable.Place('operating.ctrlj.possibleCallRightKey',   NAV_SCP, SPrefsGroupSuggestedCalls);

   (* -------------------------------------------------------- DX Cluster *)

   (* DX Cluster (proposal).  The designed page is full, so a child leaf.
     ASK FOR FREQUENCIES (asked when spotting without a radio link) and QSX
     ENABLE (split information decoded from spots) are about spots; the
     other three are the cluster's own data and console. *)
   aTable.Place('operating.ctrlj.askForFrequencies',      NAV_CLUSTERSPOTS);
   aTable.Place('operating.ctrlj.qsxEnable',              NAV_CLUSTERSPOTS);
   aTable.Place('cluster.ctrlj.spotCommentMultiplier',    NAV_CLUSTERSPOTS);
   aTable.Place('cluster.ctrlj.autoSelfSpot',             NAV_CLUSTERSPOTS);
   aTable.Place('cluster.ctrlj.selfSpotInterval',         NAV_CLUSTERSPOTS);
   aTable.Place('cluster.ctrlj.broadcastAllPacketData',   NAV_CLUSTERSPOTS);
   aTable.Place('cluster.ctrlj.consoleLines',             NAV_CLUSTERSPOTS);

   (* ----------------------------------------------------------- Network *)

   (* Network (proposal), with three the proposal put elsewhere because the
     help text names the network: STATIONS CALLSIGNS MASK filters the
     multi-op stations window, SHOW TYPED CALLSIGN shows your partly typed
     call in the Network window (proposal: Log display), and ALLOW AUTO
     UPDATE takes a correction from another station into this log
     (proposal: Files and updates). *)
   aTable.Place('network.ctrlj.computerName',             NAV_NETWORK, SPrefsGroupNetworkStations);
   aTable.Place('network.ctrlj.netStatusUpdateInterval',  NAV_NETWORK, SPrefsGroupNetworkStations);
   aTable.Place('operating.ctrlj.stationsCallsignsMask',  NAV_NETWORK, SPrefsGroupNetworkStations);
   aTable.Place('appearance.ctrlj.showTypedCallsign',     NAV_NETWORK, SPrefsGroupNetworkStations);
   aTable.Place('files.ctrlj.allowAutoUpdate',            NAV_NETWORK, SPrefsGroupNetworkStations);
   (* Issue 224, S2: which transport carries the program's HTTP requests. A
     generated row on the Network page, so no designed-form change. *)
   aTable.Place('network.httpTransport',                  NAV_NETWORK, SPrefsGroupInternet);

   (* Issue 460: the digital message settings, under the MMTTY page's designed
     DIGITAL PROGRAM PATH row (formerly MMTTY ENGINE, stage 5).  That page
     already answers "which program does RTTY";
     DIGITAL ENGINE picks MMTTY or fldigi, so the choice sits beside the MMTTY
     path rather than on a page of its own for five rows.  The fldigi rows are
     grey unless FLDIGI is chosen (TPrefsForm.ShowDigitalEngineEnables). *)
   aTable.Place('digital.selectedEngine',                         NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.cutNumbers',                     NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.leadingZeroCharacter',           NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.fldigiHost',                     NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.fldigiPort',                     NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.rightClickSendsEnter',           NAV_MMTTY, SPrefsGroupDigitalMessages);
   aTable.Place('digital.mmttyOwnsPttPort',               NAV_MMTTY, SPrefsGroupDigitalMessages);

   (* -------------------------------------------------------- Appearance *)

   (* Light or dark windows (issue 408), under the page's own controls. Only
     on macOS: it does nothing anywhere else. *)
   if MacAppearanceOffered then
      begin
      aTable.Place('appearance.macAppearance',            NAV_APPEARANCE);
      end;

   (* Appearance > Log display (proposal's new leaf).  DISTANCE MODE is the
     distance shown with the beam headings (help); the proposal's "Logging >
     Distance display" would be TR4W's diagnostic log page here. *)
   aTable.Place('appearance.ctrlj.rateDisplay',           NAV_LOGDISPLAY, SPrefsGroupRateDisplay);
   aTable.Place('appearance.ctrlj.hourDisplay',           NAV_LOGDISPLAY, SPrefsGroupRateDisplay);
   aTable.Place('appearance.ctrlj.showFrequencyInLog',    NAV_LOGDISPLAY, SPrefsGroupLogWindow);
   aTable.Place('appearance.ctrlj.columnAutosize',        NAV_LOGDISPLAY, SPrefsGroupLogWindow);
   aTable.Place('operating.ctrlj.distanceMode',           NAV_LOGDISPLAY, SPrefsGroupLogWindow);
   aTable.Place('appearance.ctrlj.userInfoShown',         NAV_LOGDISPLAY, SPrefsGroupUserInfo);
   aTable.Place('operating.ctrlj.customUserString',       NAV_LOGDISPLAY, SPrefsGroupUserInfo);

   (* ------------------------------------------------------------- Audio *)

   (* Audio > Alerts (proposal).  MISSINGCALLSIGNS FILE ENABLE has no help
     text; the model says it is a DVK setting -- it lists the callsigns with
     no recording under the DVK path -- so it sits with the voice keyer. *)
   aTable.Place('operating.ctrlj.dupeCheckSound',         NAV_AUDIO, SPrefsGroupAlerts);
   aTable.Place('operating.ctrlj.wakeUpTimeOut',          NAV_AUDIO, SPrefsGroupAlerts);
   aTable.Place('appearance.ctrlj.beepEnable',            NAV_AUDIO, SPrefsGroupAlerts);
   aTable.Place('files.ctrlj.missingcallsignsFileEnable', NAV_AUDIO, SPrefsGroupVoiceKeyer);

   (* ---------------------------------------------------- Files and updates *)

   (* Files and updates (proposal's new page) -- the country file and what is
     done with calls it cannot place. COUNTRY INFORMATION FILE stood here
     until 2026-11-21, when it was removed (nothing read it). *)
   aTable.Place('files.ctrlj.ctyUpdateCheckOnStartup',    NAV_FILES);
   aTable.Place('files.ctrlj.unknownCountryFileName',     NAV_FILES);

   (* ----------------------------------------------------------- Contest *)

   (* THE CONTEST LEAVES (NY4I: the Contest page had too many rows).  Each
     leaf is one topic, so no group headings.  Only where a control SITS
     moved: every setting keeps its scope and its key, so a contest's value
     is stored and read exactly as before.  The Contest page keeps every
     'contest.' setting not placed here -- CONTEST, CONTEST NAME and CONTEST
     TITLE among them: only General QSO writes either name into the Cabrillo
     CONTEST: line (TContestGeneralQSO.CabrilloContestName), every other
     contest writes its own Cabrillo name. *)
   aTable.Place('contest.qtcEnable',                      NAV_CONTESTQTC);
   aTable.Place('contest.qtcExtraSpace',                  NAV_CONTESTQTC);
   aTable.Place('contest.qtcMinutes',                     NAV_CONTESTQTC);
   aTable.Place('contest.qtcQrs',                         NAV_CONTESTQTC);

   (* The QSO-point and by-band rows are READ-ONLY, as they always were: the
     contest sets them (AddSettingRows never binds a read-only setting). *)
   aTable.Place('contest.qsoByBand',                      NAV_CONTESTQSO);
   aTable.Place('contest.qsoByMode',                      NAV_CONTESTQSO);
   aTable.Place('contest.qsoNumberByBand',                NAV_CONTESTQSO);
   aTable.Place('contest.qsoPointsDomesticCw',            NAV_CONTESTQSO);
   aTable.Place('contest.qsoPointsDomesticPhone',         NAV_CONTESTQSO);
   aTable.Place('contest.qsoPointsDxCw',                  NAV_CONTESTQSO);
   aTable.Place('contest.qsoPointsDxPhone',               NAV_CONTESTQSO);

   aTable.Place('contest.quickQslCwMessage',              NAV_CONTESTQUICKQSL);
   aTable.Place('contest.quickQslSsbMessage',             NAV_CONTESTQUICKQSL);
   aTable.Place('contest.quickQslKey1',                   NAV_CONTESTQUICKQSL);
   aTable.Place('contest.quickQslKey2',                   NAV_CONTESTQUICKQSL);
   aTable.Place('contest.quickQslMessage2',               NAV_CONTESTQUICKQSL);
   aTable.Place('contest.qslMode',                        NAV_CONTESTQUICKQSL);
   aTable.Place('contest.autoQslInterval',                NAV_CONTESTQUICKQSL);

   (* DIGITAL MODE ENABLE is contest-scoped and keeps that scope. *)
   aTable.Place('operating.ctrlj.digitalModeEnable',      NAV_CONTESTMODES);
   aTable.Place('contest.multipleModes',                  NAV_CONTESTMODES);

   aTable.Place('files.ctrlj.initialExchangeFilename',    NAV_CONTESTINITIALEX);
   aTable.Place('files.ctrlj.useCallHistoryFile',         NAV_CONTESTINITIALEX);
   aTable.Place('files.ctrlj.callHistoryFilename',        NAV_CONTESTINITIALEX);
   aTable.Place('contest.customInitialExchangeString',    NAV_CONTESTINITIALEX);
   aTable.Place('contest.initialExchangeCursorPos',       NAV_CONTESTINITIALEX);
   aTable.Place('contest.initialExchangeOverwrite',       NAV_CONTESTINITIALEX);
   aTable.Place('contest.reverseInitialEx',               NAV_CONTESTINITIALEX);
   aTable.Place('contest.exchangeMemoryEnable',           NAV_CONTESTINITIALEX);
   (* INITIAL EXCHANGE SOURCE (issue 391), LAST and under its own heading,
     which is the note NY4I asked for beside it: the contest normally sets
     this. Last, so the heading sits over this row alone. *)
   aTable.Place('contest.initialExchangeSource',          NAV_CONTESTINITIALEX,
                SPrefsInitialExchangeSourceNote);

   (* DOMESTIC FILENAME is shown READ-ONLY, as it always was -- the contest
     sets it.  So are the three MULT rows. *)
   aTable.Place('files.ctrlj.domesticFilename',           NAV_CONTESTMULTS);
   aTable.Place('contest.multByBand',                     NAV_CONTESTMULTS);
   aTable.Place('contest.multByMode',                     NAV_CONTESTMULTS);
   aTable.Place('contest.multSheetAutoReset',             NAV_CONTESTMULTS);
   aTable.Place('contest.multReportMinimumBands',         NAV_CONTESTMULTS);
   aTable.Place('contest.remainingMultDisplayMode',       NAV_CONTESTMULTS);
   aTable.Place('contest.countDomesticCountries',         NAV_CONTESTMULTS);
   aTable.Place('contest.showDomesticMultiplierName',     NAV_CONTESTMULTS);
   aTable.Place('contest.literalDomesticQth',             NAV_CONTESTMULTS);

   (* The Cabrillo header's CATEGORY lines. *)
   aTable.Place('contest.categoryAssisted',               NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryBand',                   NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryMode',                   NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryOperator',               NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryOverlay',                NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryPower',                  NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryStation',                NAV_CONTESTCABRILLO);
   aTable.Place('contest.categoryTransmitter',            NAV_CONTESTCABRILLO);

   (* Special contest modes and rules. *)
   aTable.Place('contest.minitourDuration',               NAV_CONTESTRULES);
   aTable.Place('contest.r150sMode',                      NAV_CONTESTRULES);
   aTable.Place('contest.rfoblMode',                      NAV_CONTESTRULES);
   aTable.Place('contest.sprintQsyRule',                  NAV_CONTESTRULES);
   aTable.Place('contest.tenMinuteRule',                  NAV_CONTESTRULES);
   aTable.Place('contest.singleBandScore',                NAV_CONTESTRULES);
   aTable.Place('contest.multipleBands',                  NAV_CONTESTRULES);

   (* Answer 5: LOG SUB TITLE heads each PRINTED log page, and CONTACTS PER
     PAGE says how many QSOs that page holds.  Neither has a reader in this
     build; the page says so.  Scope is unchanged by the move: LOG SUB TITLE is
     the station's, CONTACTS PER PAGE is set by the contest. *)
   aTable.Place('operating.ctrlj.logSubTitle',            NAV_PRINTEDLOG);
   aTable.Place('appearance.ctrlj.contactsPerPage',       NAV_PRINTEDLOG);

   (* ---------------------------------------------------------- Advanced *)

   (* Advanced (proposal): an internal constant of the distance calculation,
     reachable but out of the way.  Its validation is unchanged. *)
   aTable.Place('operating.ctrlj.radiusOfEarth',          NAV_ADVANCED);
end;

function PrefsPlacements: TPrefsPlacements;
begin
   if gPlacements = nil then
      begin
      gPlacements := TPrefsPlacements.Create;
      DeclarePrefsPlacements(gPlacements);
      end;
   Result := gPlacements;
end;

function IsHoldingPageKey(const aKey: string): boolean;
var
   p: string;
begin
   Result := False;
   for p in PREFS_HOLDING_PREFIXES do
      begin
      if UnicodeSameText(Copy(aKey, 1, Length(p)), p) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

// WHERE THE FIRST-OPEN SECOND GOES.  NY4I reported a noticeable delay the first
// time Preferences opens after startup and none on later opens -- which points
// at construction rather than at Show, but "points at" is not a measurement.
// The form went from 67 designed controls to 347 in one day, and construction
// also enumerates the serial ports and pours TRCLUSTER.DAT into a combo, so
// there are three credible suspects and no way to pick between them by reading.
//
// KEPT after the fix, not deleted with it.  "Preferences is slow" is a report
// that will come again -- a new panel, a bigger file, a slower machine -- and
// the whole reason this one took a build to answer is that there was no number
// anywhere.  The cost is a handful of QueryPerformanceCounter calls.
//
// TOTALS at Info, PHASES at Debug.  An operator reporting slowness should not
// have to reconfigure logging to give a useful number, but fifteen lines per
// open is noise in everybody else's log.  Each call restarts the watch, so the
// phases are individual costs and sum to the total.
procedure LogPhase(var aWatch: TStopwatch; const aName: string;
                   const aIsTotal: boolean = False);
begin
   if aIsTotal then
      begin
      logger.Info('[Prefs] %-22s %5d ms', [aName, aWatch.ElapsedMilliseconds]);
      end
   else
      begin
      logger.Debug('[Prefs] %-22s %5d ms', [aName, aWatch.ElapsedMilliseconds]);
      end;
   aWatch := TStopwatch.StartNew;
end;

// OPENING A SETTINGS WINDOW MUST NOT BE ABLE TO TAKE DOWN A CONTEST LOGGER.
// An exception escaping here reaches the message loop, and under FPC that is a
// bare "RTE 217" on the console with no class, no message and no location --
// which is exactly the state the LCL port was in when this guard was written
// (2026-08-13).  The handler is PERMANENT, not a debugging aid to be removed
// once that fault is found: an operator mid-contest should lose Preferences,
// not the log.
//
// The phase string is the diagnostic.  gPrefsForm is nil on entry to the first
// open and a failing constructor destroys its own instance, so a construction
// failure leaves the global nil and the next open retries cleanly; a failure
// after that point leaves a form that exists but may not be usable, which the
// phase name distinguishes in the log.
procedure ShowPreferences;
var
   sw: TStopwatch;
   phase: string;
begin
   sw := TStopwatch.StartNew;
   phase := 'construct';

   try
      if gPrefsForm = nil then
         begin
         gPrefsForm := TPrefsForm.Create(nil);

         // NO OWNER FORM, like every other modeless tool window (issue #1,
         // 2026-10-29).  Owned by the main window, Preferences could never be
         // covered by it, so clicking the main window did not raise the main
         // window.
         //
         // THE TRADE, for the bench to judge: ownership was added here on
         // 2026-08-23 because, unowned, switching to another program and back
         // brought the MAIN window forward and left this one behind it (NY4I).
         // See LeaveFormUnowned.
         LeaveFormUnowned(gPrefsForm);

         LogPhase(sw, 'CONSTRUCT first open', True);
         end;

      phase := 'show';
      gPrefsForm.Show;

      phase := 'bring to front';
      gPrefsForm.BringToFront;
      LogPhase(sw, 'Show + BringToFront');
   except
      on E: Exception do
         begin
         logger.Error(Format('[Prefs] FAILED during %s: %s: %s',
                             [phase, E.ClassName, E.Message]));
         ShowMessage(Format(TC_PREFERENCESCOULDOPENEDS + #13#10 +
                            '%s: %s'#13#10#13#10 +
                            'Logging continues normally; see tr4w.log.',
                            [phase, E.ClassName, E.Message]));
         end;
      end;
end;

function PreferencesHasUnsavedWork: boolean;
begin
   Result := (gPrefsForm <> nil) and gPrefsForm.HasUnsavedWork;
end;

function PreferencesIsShowing: boolean;
begin
   Result := (gPrefsForm <> nil) and gPrefsForm.Visible;
end;

procedure BringPreferencesToFront;
begin
   if (gPrefsForm <> nil) and gPrefsForm.Visible then
      begin
      gPrefsForm.BringToFrontWithEditors;
      end;
end;

function ConfirmPortConflicts(const aConflicts: string): boolean;
begin
   (* MB_DEFBUTTON2 MADE **NO** THE DEFAULT, and that is deliberate -- this
     asks whether to activate a profile whose ports collide.  The marker
     therefore sits last, applying to mrNo, exactly as YesOrNo in MainUnit does
     and the opposite of the remove-radio prompt.  Getting it the wrong way
     round would put a known-broken profile one reflexive Enter away. *)
   Result := QuestionDlg('TR4W', LclText(Format(TC_PREFS_PORTCONFLICT, [aConflicts])),
                         mtWarning, [mrYes, mrNo, 'IsDefault'], 0) = mrYes;
end;

procedure PreferencesReloadAfterExternalSave;
begin
   if (gPrefsForm = nil) or gPrefsForm.Visible then
      begin
      (* VISIBLE IS THE CALLER'S BUG, not something to paper over here: a
        reload would throw away what the operator is editing.  The wizard
        refuses to open while Preferences shows (PreferencesIsShowing). *)
      Exit;
      end;
   (* DiscardChanges is exactly "throw the working copy away and reload from
     disk" -- the Cancel path -- and a hidden form has nothing unsaved. *)
   gPrefsForm.DiscardChanges;
end;

function ShowPreferencesAtPage(const aTag: NativeInt): boolean;
begin
   Result := False;
   ShowPreferences;
   if gPrefsForm = nil then
      begin
      Exit;
      end;
   Result := gPrefsForm.SelectPage(aTag);
end;

function ShowPreferencesAtRadioSlot(aSlot: integer): boolean;
begin
   Result := ShowPreferencesAtPage(NAV_RADIOS);
   if Result then
      begin
      gPrefsForm.EditRadioInSlot(aSlot);
      end;
end;

function ShowPreferencesAtExternalLogger(const aLoggerId: string): boolean;
begin
   Result := ShowPreferencesAtPage(NAV_EXTERNALLOGGER);
   if Result and (aLoggerId <> '') then
      begin
      gPrefsForm.SelectExternalLogger(aLoggerId);
      end;
end;

function ShowPreferencesForCommand(const aCommand: string): boolean;
var
   ctl: TWinControl;
begin
   Result := False;

   // Open first: the form has to exist before it can be asked which control
   // edits a command, and the operator should see Preferences either way. A
   // command we cannot locate is still better served by an open Preferences
   // window than by nothing at all.
   ShowPreferences;

   if gPrefsForm = nil then
      begin
      Exit;
      end;

   try
      ctl := gPrefsForm.ControlForCommand(aCommand);
      if ctl = nil then
         begin
         // NOT silent. This is the failure the old Ctrl-J path hid by selecting
         // row 0; if a command ever loses its control, the log says which one.
         logger.Warn('[Prefs] no control edits "%s" -- opened Preferences ' +
                     'without a deep link', [aCommand]);
         Exit;
         end;

      gPrefsForm.FocusControlOnItsSection(ctl);
      Result := True;
      logger.Debug('[Prefs] deep link -> %s (%s)', [aCommand, ctl.Name]);
   except
      on E: Exception do
         begin
         logger.Error('[Prefs] deep link to "%s" failed: %s: %s',
                      [aCommand, E.ClassName, E.Message]);
         end;
      end;
end;


{ Supplies the store a graduated setting should write to.

  A plain function, not a method, because ActiveStoreProvider is a `function:
  TObject` -- deliberately, so uSettingsLegacy does not have to know this form
  exists.  It reads the single form instance, as the rest of this unit does.

  Nil-safe on purpose: a provider that returned a dangling store would corrupt
  a save rather than fail one. }
function ProvideActiveStore: TObject;
begin
   if gPrefsForm <> nil then
      begin
      Result := gPrefsForm.FStore;
      end
   else
      begin
      Result := nil;
      end;
end;

const
   (* THE RESULT LIST HAS NO CAP. It was cut at twelve rows with nothing to
     say so, and a thirteenth setting was simply not there. The grid now holds
     every row uPrefsSearch's Rank returns and scrolls; a few hundred string
     cells are cheap to fill (a combo's 726 Items were not, which is where
     the old cut came from). The footer says when more match than show. *)
   SEARCH_COL_CAPTION = 0;
   SEARCH_COL_WHERE   = 1;

   (* 96-dpi sizes, through Scale96ToForm where they are applied after the
     form was scaled (LayOutSearchOverlay). The row height and the overlay's
     first bounds are set in the constructor, before the LCL scales the form,
     so they are written as they are. *)
   SEARCH_ROW_HEIGHT_96     = 26;   // room to breathe; a font-tall row is cramped
   SEARCH_OVERLAY_LEFT_96   = 4;
   SEARCH_OVERLAY_WIDTH_96  = 600;  // over the tree and most of the page
   SEARCH_BOTTOM_MARGIN_96  = 8;    // the overlay stops this far above the form's edge
   SEARCH_BAR_ALLOWANCE_96  = 22;   // the vertical scroll bar, kept out of the columns
   SEARCH_CELL_PAD_96       = 16;   // the grid's text inset on both sides of a cell
   SEARCH_WHERE_MIN_96      = 120;  // the Where column's floor
   SEARCH_FOOTER_PAD_96     = 4;    // the footer's spacing on every side

   (* Between the levels of a Where path: 'Hardware > CW keyers'. *)
   SEARCH_PATH_SEPARATOR = ' > ';

(* As the form is designed, before anything gives a label another color. *)
procedure TPrefsForm.FindHintLabels;
var
   i: integer;
begin
   for i := 0 to ComponentCount - 1 do
      begin
      if (Components[i] is TLabel) and (TLabel(Components[i]).Font.Color = clGrayText) then
         begin
         SetLength(FHintLabels, Length(FHintLabels) + 1);
         FHintLabels[High(FHintLabels)] := TLabel(Components[i]);
         end;
      end;
end;

(* EVERY DESIGNED BOX IS NAMED FOR A SCREEN READER (issue 278), by the label
  linked to it in the .lfm; the search box, which has none, by its own hint.
  The rows made in code are named as they are bound. *)
procedure TPrefsForm.NameDesignedInputs;
var
   i: integer;
   input: TControl;
begin
   ApplyAccessibleName(edtSearch, edtSearch.TextHint);
   for i := 0 to ComponentCount - 1 do
      begin
      if (Components[i] is TCustomEdit) or (Components[i] is TCustomComboBox) then
         begin
         input := TControl(Components[i]);
         ApplyAccessibleName(input, CaptionOfLabelFor(input));
         end;
      end;
end;

(* The designed colors that are not the system's, and the hints: the rest follow
  by themselves. *)
procedure TPrefsForm.ApplyDrawnColors(Sender: TObject);
var
   hint: TLabel;
begin
   for hint in FHintLabels do
      begin
      hint.Font.Color := QuietText;
      end;
   lblStationProblem.Font.Color  := RoleColor(crErrorText);
   lblClusterNameNote.Font.Color := RoleColor(crErrorText);
   lblScoreVerifyNote.Font.Color := RoleColor(crWarningText);
   cardDVK.Color                 := RoleColor(crCardEdge);
end;

constructor TPrefsForm.Create(AOwner: TComponent);
begin
   // Create, NOT CreateNew -- the inherited constructor streams uPrefsForm.fmx.
   // See uRadioEditForm for the full reasoning; this form followed it.
   //
   // SIZE AND BORDER ARE PROPERTIES IN THE DESIGNER NOW, and the reasoning does
   // not survive in a .fmx, so it is recorded here.  Fixed size on purpose
   // (BorderStyle Single, no maximize): every control has a fixed position and
   // width, so a resize would only add whitespace, and a maximize button on a
   // form that cannot use the space is a promise the dialog does not keep.  The
   // three footer buttons are anchored [akRight, akBottom] regardless -- they
   // were once placed from ClientWidth/ClientHeight without anchors and
   // stranded in mid-air on resize (NY4I, 2026-08-05).
   FTiming := TStopwatch.StartNew;
   inherited Create(AOwner);
   PutDefaultButtonLast(btnOK, btnApply);

   (* THE EYE BESIDE EACH PASSWORD. After the .lfm has streamed, because
     the toggle takes its size and position from the field it attaches
     to -- see uPasswordReveal. *)
   AttachPasswordReveal(edtClusterPassword);
   AttachPasswordReveal(edtNetPassword);
   (* The Tailcat address carries the tunnel's key, so it is masked and
     revealed exactly like the password above it (issue 293). *)
   AttachPasswordReveal(edtNetTailcat);
   AttachPasswordReveal(edtHamScorePass);

   (* EACH STATION FIELD IS CHECKED WHEN IT LOSES FOCUS AND AS IT IS EDITED
     (NY4I, 2026-11-16: "Why not do the edit when focus leaves the field").
     One pair of handlers for the list, assigned here so the list in
     StationFields is the only place that names the fields. *)
   WireStationFieldEvents;
   FindHintLabels;
   WatchDrawingDark(Self, ApplyDrawnColors);
   LogPhase(FTiming, 'stream .lfm');

   // English lives in the .fmx; TranslateForm overrides only what a language
   // table supplies and leaves the designed text alone otherwise.  Today no
   // lookup is assigned, so this is a no-op and the designer is the UI.
   TranslateForm(Self);
   LogPhase(FTiming, 'TranslateForm');

   lblRotatorTCP.Caption := SRotatorTCPPort;
   lblRotatorNote.Caption := SRotatorTransportNote;
   FRotatorFinder := TRT21FindButton.Create(Self, edtRotatorIP, edtRotatorTCP,
                                          btnFindRotator, UseFoundRotator);

   (* The plain-http note's text is the resourcestring, so it is translated
     whichever catalogue key a language carries; the .lfm holds the same
     English for the designer. *)
   lblHamScoreHttpNote.Caption := SHamScorePlainHttpNote;
   (* THE CERTIFICATE BOXES AND THE SCORE BOARD'S WARNING (issue 256): captions
     from the resourcestrings, UTF-8 for the LCL. The HamScore note label
     carries the plain-http note OR the unverified warning
     (ShowHamScorePlainHttpNote), since the two never apply together. *)
   chkHamScoreVerify.Caption  := UTF8Encode(SVerifyServerCaption);
   chkScoreVerify.Caption     := UTF8Encode(SVerifyServerCaption);
   lblScoreVerifyNote.Caption := UTF8Encode(SVerifyServerOffWarning);
   (* THE TAILCAT ADDRESS ROW (issue 293): its label and hint from the
     resourcestrings; the .lfm holds the same English for the designer. *)
   lblNetTailcat.Caption     := UTF8Encode(SPrefsNetTailcatCaption);
   lblNetTailcatHint.Caption := UTF8Encode(SPrefsNetTailcatHint);
   chkNetUseTailcat.Caption  := UTF8Encode(SPrefsNetUseTailcat);
   (* Same pattern: it names the pages below Operating, and CW left them
     (issue 235). *)
   lblOperatingInfo.Caption := SPrefsOperatingInfo;
   (* Same pattern again (issue 264): the keyer library left CW Settings for
     Hardware > CW keyers, and these three sentences say where each half is. *)
   lblHardwareInfo.Caption    := SPrefsHardwareInfo;
   lblSO2RBoxHeading.Caption  := UTF8Encode(SPrefsNavSO2RBox);
   lblCWKeyersPointer.Caption := SPrefsCWKeyersPointer;
   lblKeyersCWPointer.Caption := SPrefsKeyersCWPointer;
   ApplyMainCallsignCaptions;
   (* THE APPEARANCE PAGE (2026-11-21). NumbersOnly is not published by
     TSpinEdit, so it is set here (see uAutoCQForm). *)
   spnFontSize.NumbersOnly := True;

   // In code as well as in the resource: losing these is invisible -- the form
   // still opens and still looks right, having silently stopped registering its
   // window handle with the FMX coexistence layer, which is what keyboard
   // handling depends on.
   OnShow  := FormShow;
   OnClose := FormClose;

   FStore := TRadioConfigStore.Create;
   FKeyerStore := TKeyerConfigStore.Create;
   FUDPConfig := TUDPBroadcastConfig.Create;

   // Hand the WORKING COPY to the settings registry, so a graduated setting
   // (RegisterStoredSetting) writes to the store this form will save, not to a
   // fresh one loaded from disk. That is what keeps Cancel meaning Cancel.
   // Cleared in the destructor -- a provider outliving the form would hand out
   // a freed store.
   uSettingsLegacy.ActiveStoreProvider := ProvideActiveStore;

   // BEFORE SelectFirstSection, which selects the first top-level node and so
   // has nothing to select until the tree exists.  Under FMX the 27 nav items
   // were streamed with the form and no call was needed; the LCL cannot stream
   // them (see BuildNavTree), and the port left the routine written but
   // uncalled -- which opened Preferences with an empty navigation strip and no
   // error anywhere, because an empty tree is not a failure to any layer here.
   BuildNavTree;
   LogPhase(FTiming, 'BuildNavTree');

   // THE SEARCH RESULTS OVERLAY, created here rather than streamed.
   //
   // A child of the FORM, not of the nav strip or the content panel: it has to
   // straddle both, exactly as the Windows Settings drop-down spills over the
   // page beneath it. Parenting it to either one would clip it at that control's
   // edge.
   //
   // Created in code, so it is a private field and NOT published -- a published
   // field with no component in the .lfm is what Lint-FormFields exists to
   // catch.
   //
   // A PANEL HOLDING THE GRID AND ITS FOOTER, shown and hidden as one. Its
   // height is set per search (LayOutSearchOverlay); these bounds are the
   // designed 96-dpi ones, written before the LCL scales the form.
   FSearchPanel := TPanel.Create(Self);
   FSearchPanel.Parent      := Self;
   FSearchPanel.Visible     := False;
   FSearchPanel.TabStop     := False;
   FSearchPanel.BevelOuter  := bvNone;
   FSearchPanel.BorderStyle := bsSingle;
   FSearchPanel.Color       := clWindow;
   FSearchPanel.ParentColor := False;
   FSearchPanel.SetBounds(SEARCH_OVERLAY_LEFT_96, edtSearch.Top + edtSearch.Height + 1,
                          SEARCH_OVERLAY_WIDTH_96, 200);

   FSearchStatus := TLabel.Create(FSearchPanel);
   FSearchStatus.Parent      := FSearchPanel;
   FSearchStatus.Align       := alBottom;
   FSearchStatus.BorderSpacing.Around := SEARCH_FOOTER_PAD_96;
   FSearchStatus.Font.Color  := QuietText;
   FSearchStatus.Caption     := '';
   FSearchStatus.Visible     := False;

   FSearchGrid := TStringGrid.Create(FSearchPanel);
   FSearchGrid.Parent      := FSearchPanel;
   FSearchGrid.Align       := alClient;
   FSearchGrid.BorderStyle := bsNone;
   (* FOCUS BELONGS TO THE BOX. TabStop keeps Tab off the grid, and
     csNoFocus keeps a CLICK off it: TCustomGrid.MouseDown focuses the grid
     unless csNoFocus is set, and the box's OnExit would then close the list
     before the click could choose a row. *)
   FSearchGrid.TabStop      := False;
   FSearchGrid.ControlStyle := FSearchGrid.ControlStyle + [csNoFocus];
   FSearchGrid.FixedCols    := 0;
   FSearchGrid.FixedRows    := 0;
   FSearchGrid.ColCount     := 2;
   FSearchGrid.RowCount     := 0;
   (* A list, not a sheet: whole rows, no lines, no editing, no range. The
     selection is the grid's own colour, and stays coloured while the box,
     not the grid, has the focus. *)
   FSearchGrid.Options      := [goRowSelect, goThumbTracking];
   FSearchGrid.FadeUnfocusedSelection := False;
   FSearchGrid.DefaultRowHeight := SEARCH_ROW_HEIGHT_96;
   FSearchGrid.ScrollBars   := ssAutoVertical;
   FSearchGrid.OnMouseUp      := SearchGridMouseUp;
   FSearchGrid.OnPrepareCanvas := SearchGridPrepareCanvas;
   FSearchGrid.OnExit         := SearchGridExit;
   (* A click on the page area closes the list; each page's scroll box does
     the same (MakeDesignedPagesScroll, NewGeneratedPage). *)
   layContent.OnMouseDown := SearchPageMouseDown;
   LogPhase(FTiming, 'SearchOverlay');

   SelectFirstSection;
   LogPhase(FTiming, 'SelectFirstSection');
   LoadStore;
   FSavedRotatorEndpoint := LiveRotatorEndpointKey(FStore);
   LogPhase(FTiming, 'LoadStore');
   RefreshAll;
   LogPhase(FTiming, 'RefreshAll');

   // AFTER the form is populated, so that loading cannot mark it dirty even if
   // a future Load routine forgets to set Loading.  Belt and braces on purpose:
   // the cost of getting this wrong is a save prompt on an untouched window.
   HookDirtyMarkers(Self);
   LogPhase(FTiming, 'HookDirtyMarkers');

   NameDesignedInputs;
   LogPhase(FTiming, 'NameDesignedInputs');

   // THE TEST BUTTONS BESIDE THE ONLINE SCORING ADDRESSES (issue 251). AFTER the
   // dirty hooks: a tester chains the edit's OnChange, and HookDirtyMarker only
   // installs MarkDirty on an edit that has none. A test saves nothing and
   // marks nothing; it asks the text in the box, saved or not, what it answers.
   (* Each row that has a certificate box hands it over, so the test uses the
     row's own choice, as the real call does (issue 256). The Reading URL has
     none: its real use is the operator's browser. *)
   TUrlTester.Create(Self, edtHamScoreURL,  btnHamScoreTest,  lblHamScoreTestResult,
                     chkHamScoreVerify, 'HamScore');
   TUrlTester.Create(Self, edtScorePostURL, btnScorePostTest, lblScorePostTestResult,
                     chkScoreVerify, 'score posting');
   TUrlTester.Create(Self, edtScoreReadURL, btnScoreReadTest, lblScoreReadTestResult);

   // Through the SETTER, so the button starts greyed.  A freshly opened window
   // has nothing unsaved, but the designer leaves every button enabled, and
   // FDirty being False by default would never say so.
   Dirty := False;

   (* A right-click in the band map or the cluster window changes the special
     calls list while this form shows it. Taken off in the destructor. *)
   AddSpecialCallsObserver(SpecialCallsChanged);
   Screen.AddHandlerActiveControlChanged(ActiveControlMoved);
end;

(* The navigation strip is widened to its widest caption here, and the park
  list given its height, not in the constructor: the inherited call has by then
  scaled the form, so the text and the controls are measured at the same size
  (uLCLApplication.InitLCLApplication). *)
procedure TPrefsForm.AfterConstruction;
begin
   inherited AfterConstruction;
   FitNavWidth;
end;

// The nav sections are DESIGNED, not built here -- add one in the IDE, set its
// Tag, and wire it.  That is only possible because the section is identified by
// Tag: TComponent.Tag is PUBLISHED, so it streams and appears in the Object
// Inspector, whereas TWinControl.TagString is public and can do neither.  The
// first version of this form keyed the nav off TagString and so had to build the
// items in code and Clear them on every construction -- which silently threw
// away anything added in the designer (NY4I found it that way, 2026-08-06).
//
// The old code also compared TagString against the CAPTION constant, so
// translating the nav would have broken section switching.  A Tag cannot be
// translated, which is the point.
(* THE BUSY CURSOR, AND WHY IT IS NOT TScreen.Cursor.

  crHourGlass through the LCL sets a value that only takes effect when the
  widget set next processes a message -- and the operations these wrap
  (loading the cluster server list, applying a radio config) BLOCK without
  pumping, which is exactly when the operator needs to see it.  The Win32
  call changes the cursor now, and it survives the whole operation for the
  same reason: nothing is running that would reset it.  Windows restores it
  naturally on the first WM_SETCURSOR after the call returns.

  Off Windows this does nothing, deliberately.  A busy cursor is feedback,
  not function; every widget set has its own answer and guessing at three of
  them to reproduce a courtesy is not worth a wrong one.  When the blocking
  work moves off the UI thread -- which is the real fix on every platform --
  both of these go away.

  NAMED, RATHER THAN {$IFDEF}'d AT FOUR CALL SITES, which is what this unit
  had: four copies of SetCursor(LoadCursor(0, IDC_WAIT)) and their partners,
  each with its own comment explaining the same thing. *)
procedure TPrefsForm.ShowBusyCursor;
begin
{$IFDEF WINDOWS}
   Windows.SetCursor(Windows.LoadCursor(0, IDC_WAIT));
{$ENDIF}
end;

procedure TPrefsForm.RestoreCursor;
begin
{$IFDEF WINDOWS}
   Windows.SetCursor(Windows.LoadCursor(0, IDC_ARROW));
{$ENDIF}
end;

procedure TPrefsForm.SelectFirstSection;
var
   wanted: TTreeNode;
begin
   // Chevrons before the selection, so the tree is already drawing the way it
   // will keep drawing when the operator first sees it.
   ApplyChevrons;

   // Selecting fires tvNavChange, which shows the matching panel.  Done here
   // rather than by streaming a selection from the .fmx: OnChange would then
   // fire part-way through loading the form, with the panels it switches not
   // yet streamed in.
   //
   // HARDWARE by tag, not the first row.  Opening on whatever happens to be top
   // of the tree would show the operator the "not migrated yet" placeholder as
   // their first impression of Preferences -- and it would change again the next
   // time the nav is reordered in the designer.
   //
   // GlobalCount / ItemByGlobalIndex, NOT Count / Items[].  On a TTreeView those
   // are different sets: Count is Content.ControlsCount -- ROOT ITEMS ONLY --
   // while GlobalCount walks the whole tree.  Since External Software now has
   // children, the root-only form would silently fail to find any child section
   // by tag, and the failure would look like "that section just doesn't open".
   // Read from ComCtrls rather than assumed.
   // ForEachNavItem, not GlobalCount: with the tree starting COLLAPSED the
   // global list stops at a collapsed parent, so a section that lives under one
   // could not be found by tag at all.  Hardware is a root item today and would
   // survive either way -- but "the default section happens to be at the root"
   // is not something to depend on, and the next default might not be.
   FNavWanted := nil;
   ForEachNavItem(NoteRadiosNavItem);
   wanted := FNavWanted;

   if wanted <> nil then
      begin
      tvNav.Selected := wanted;
      Exit;
      end;

   // No Hardware row at all: fall back to the first, so the window is never
   // left with nothing selected.
   if tvNav.Items.TopLvlCount > 0 then
      begin
      tvNav.Selected := tvNav.Items.TopLvlItems[0];
      end;
end;

destructor TPrefsForm.Destroy;
begin
   Screen.RemoveHandlerActiveControlChanged(ActiveControlMoved);
   RemoveSpecialCallsObserver(SpecialCallsChanged);
   FreeAndNil(FRotatorFinder);
   // Before FStore goes: a provider still pointing here would hand a freed
   // store to the next setting that tried to save.
   uSettingsLegacy.ActiveStoreProvider := nil;

   (* A focus hold still queued must not run on a freed form. *)
   Application.RemoveAsyncCalls(Self);

   FreeAndNil(FBindings);
   FreeAndNil(FCommandHelp);   // after the bindings, which point at it
   FreeAndNil(FSearchRanker);
   FreeAndNil(FLoaded);
   FreeAndNil(FStationShown);
   FreeAndNil(FExchangeWatch);
   FreeAndNil(FColorsInForce);
   FreeAndNil(FColorElements);
   FreeAndNil(FPalette);
   FreeAndNil(FEditClone);
   FreeAndNil(FKeyerEditClone);
   FreeAndNil(FUDPEditClone);
   FreeAndNil(FKeyerStore);
   FreeAndNil(FStore);
   FreeAndNil(FUDPConfig);

   (* THE WINDOW GOES BEFORE THE SCROLL BARS (issue 498). The LCL's
     TScrollingWinControl.Destroy frees both scroll bar objects and only then
     destroys the window. On macOS taking the window down scrolls it once more,
     and that message is handed to the freed (nil) scroll bar: an access
     violation in TControlScrollBar.ScrollHandler as TR4W closed. *)
   if HandleAllocated then
      begin
      DestroyHandle;
      end;
   inherited Destroy;
end;


{ ------------------------------------------------------------ the store --- }

// The store paths live in uRadioConfigApply, because STARTUP needs them too
// and must not depend on this UI unit.  Two spellings of the same path is
// precisely the divergence this whole change is about.
function TPrefsForm.StoreFileName: string;
begin
   Result := RadioStoreFileName;
end;

function TPrefsForm.LegacyStoreFileName: string;
begin
   Result := LegacyRadioStoreFileName;
end;

procedure TPrefsForm.LoadStore;
var
   ini: TIniFile;
   udp: TUDPBroadcastConfig;
   err: string;
begin
   // 0. The UDP settings, through the SAME call startup uses.  That function
   //    reads the JSON section when it is there and seeds from the operator's
   //    tr4w.ini when it is not, so the dialog and startup cannot disagree
   //    about what is configured -- which they would the moment either grew its
   //    own copy of the fall-back rule.
   udp := LoadUDPForStartup(StoreFileName, SettingsDirectory + 'tr4w.ini');
   try
      FUDPConfig.Assign(udp);
   finally
      udp.Free;
   end;

   // 1. The JSON store, if there is one.  Via uTR4WConfigFile, which loads
   //    EVERY library sharing the file -- radios, profiles and keyers -- so the
   //    two stores can never drift out of step through separate reads.
   if LoadConfig(StoreFileName, FStore, FKeyerStore, err) then
      begin
      Exit;
      end;

   // A file that EXISTS but would not parse is worth a line in the log: the
   // fall-through below is about to present an empty library, and "my radios
   // vanished" is a much harder question to answer without this.
   if FileExists(StoreFileName) then
      begin
      logger.Warn('[Preferences] %s could not be read (%s) -- falling back', [StoreFileName, err]);
      end;

   // 2. The ini store from before F-5a, migrated once.  Saving it back out in
   //    JSON is deliberate: without that the migration would run on every open
   //    and an operator's later edits would keep being overwritten by the ini.
   if FileExists(LegacyStoreFileName) then
      begin
      ini := TIniFile.Create(LegacyStoreFileName);
      try
         FStore.LoadFrom(ini);
      finally
         ini.Free;
      end;

      if FStore.RadioCount > 0 then
         begin
         logger.Info('[Preferences] migrated %d radio(s) from %s to %s',
                     [FStore.RadioCount, LegacyStoreFileName, StoreFileName]);
         SaveConfig(StoreFileName, FStore, FKeyerStore, FUDPConfig);
         Exit;
         end;
      end;

   // 3. First run of all: build the library from the configuration the operator
   //    already has, rather than presenting an empty list to someone with two
   //    working radios.  The legacy file is opened READ-ONLY -- seeding must
   //    not be able to damage a configuration still in use.
   (* The same routine start-up calls (issue 443), so the two cannot disagree
     about what is seeded. Saved when the operator presses OK, as before. *)
   SeedRadioLibraryFromLegacyIni(FStore);
end;

(* WHAT THE OPERATOR IS SHOWN WHEN THE SETTINGS FILE COULD NOT BE WRITTEN,
  and the log line for it (issue 311). The log keeps one line with the whole
  path; the message names the file and its folder on lines of their own --
  see SPrefsSettingsNotSaved for why. *)
function SettingsNotSavedText(const aFileName, aCause: string): string;
begin
   logger.Error('[Preferences] Could not write %s: %s', [aFileName, aCause]);
   Result := Format(SPrefsSettingsNotSaved,
                    [ExtractFileName(aFileName),
                     ExcludeTrailingPathDelimiter(ExtractFilePath(aFileName)),
                     aCause]);
end;

(* ASKED BEFORE ANYTHING IS WRITTEN, so a library that cannot be saved leaves the
  running program as it was. *)
function TPrefsForm.StoreReadyToSave(out aError: string): boolean;
begin
   Result := FStore.Validate(aError);
   if not Result then
      begin
      Exit;
      end;
   (* THE PROFILE SHOWN AND THE ONE IN USE. Another saved one is refused when it
     is chosen: it must not stop an unrelated change here. *)
   aError := DescribeTwoWinKeyers(FKeyerStore, CurrentProfile);
   if aError = '' then
      begin
      aError := DescribeTwoWinKeyers(FKeyerStore, FStore.ActiveProfile);
      end;
   Result := aError = '';
   if not Result then
      begin
      Exit;
      end;
   Result := LiveRotatorsReadyToSave(aError);
   if not Result then
      begin
      Exit;
      end;
   // The UDP settings are validated on the SAME footing as the radio library:
   // a duplicated endpoint or a row carrying nothing is refused here rather
   // than discovered as silence on the wire.
   Result := FUDPConfig.Validate(aError);
end;

function TPrefsForm.ApplyEditedPages: boolean;
begin
   FPagesRefused := '';
   FFirstRefusedOnPage := nil;
   (* FIRST, and it can say no: a callsign that looks wrong is asked about, and
     then nothing else is written either. *)
   Result := SaveStationPanel;
   if not Result then
      begin
      Exit;
      end;
   SaveExternalSoftwarePanels;
   SaveHardwarePanel;
   SaveClusterPanels;
   SaveRemainingPanels;
   (* The log level and the traces, which SaveLoggingPanel put in the store. *)
   ApplyLoggingSettings(FStore);
end;

function TPrefsForm.SaveStore(out aError: string): boolean;
var
   tciPort: integer;
   clashRadio: string;
   bindErrors: string;
   refused: string;
   firstRefused: TWinControl;
begin
   aError := '';
   Result := True;
   FLoggersNotApplied := 0;

   // REPORTED HERE, once, and all of them together: a panel of thirty settings
   // that showed one problem per visit would take thirty visits to correct.
   (* THE HAND-WIRED PAGES' REFUSALS TOO (issue 532), which ApplyEditedPages
     collected: they used to be dropped with nothing said. *)
   refused := FPagesRefused;
   firstRefused := FFirstRefusedOnPage;
   FPagesRefused := '';
   FFirstRefusedOnPage := nil;
   if FBindings <> nil then
      begin
      FBindings.SaveAll(bindErrors);
      refused := refused + bindErrors;
      if firstRefused = nil then
         begin
         firstRefused := FBindings.FirstRefusedControl;
         end;

      (* AND TELL THE OTHER POSITIONS what changed among the shared settings
        (issue 315), once per Save: the bound ones just now, the hand-wired ones
        in ApplyEditedPages. Before a refusal is reported, because what was
        accepted is in force here whatever follows. *)
      ShareNotedPreferenceChanges;

      if refused <> '' then
         begin
         ShowMessage(TC_THESEENTRIESWEREACCEPTEDBEENSAVED
                     + sLineBreak + sLineBreak + refused);
         (* THE DIALOG STAYS OPEN (NY4I, 2026-12-17). It used to carry on, return
           True and let OK close Preferences over the entry it had just
           refused: a blank Weight was reported, the window vanished, and
           there was no chance to correct it. The accepted values are in force;
           the next OK or Apply saves everything, this entry with it.
           aError stays '' because the box above has said it, and the callers
           show a non-empty aError. *)
         aError := '';
         Result := False;
         (* AND THE CURSOR GOES INTO THE FIELD THAT WAS REFUSED, on its own
           page (NY4I, 2026-12-17), the first one when there are several. *)
         FocusControlOnItsSection(firstRefused);
         Exit;
         end;
      end;

   (* The cluster window's lines and the band map are painted with colours
     chosen here, and nothing else asks for them to be drawn again. The band
     map's decay time and cell sizes show at the same redraw. *)
   TelnetConsoleRepaint;
   SpotsList.RequestRepaint;

   try
      // BEFORE the write, and this is THE save path.  The colour rows are not
      // bindings -- they edit TWindows, not settings -- so SaveAll does not know
      // about them and they have to be folded into the store by hand.
      //
      // The first version called this from the LEGACY MIGRATION branch above,
      // which only runs on a station being converted from the old radio ini, so
      // on every ordinary save it never ran at all: colours applied on screen,
      // the store's "colors" stayed {}, and the next start restored the
      // defaults (NY4I, 2026-08-22: "I changed and saved values of certain
      // colors but when I started up again, they were reverted black").
      SaveColorRows;

      SaveCabrilloDefaults;

      (* THE PROFILE IN USE RECORDS THE TWO RADIO MODE THE SETTINGS NOW HOLD: an
        edit of either box was saved above, as the bound one; without an edit
        this is what a function key made of it meanwhile. *)
      if FStore.ActiveProfile <> nil then
         begin
         FStore.ActiveProfile.TwoRadioMode := StationTwoRadioMode;
         end;

      // Every library in one atomic write -- see uTR4WConfigFile.
      (* SaveConfig REPORTS a refused write instead of raising (issue 165),
        so the handler below no longer sees it: the same report is made
        here, and nothing after the write runs on a store the file does not
        hold. *)
      if not SaveConfig(StoreFileName, FStore, FKeyerStore, FUDPConfig) then
         begin
         aError := SettingsNotSavedText(StoreFileName, LastConfigWriteFailure);
         Result := False;
         Exit;
         end;

      (* The export reads the header defaults through their own cache. *)
      InvalidateCabrilloHeader;

      { AND REPOINT THE CLUSTER WINDOW'S DROP-DOWN AT THE EDITED LIBRARY,
        without changing what the operator has selected there. Adding or
        renaming a cluster must not silently move the window to a different
        server -- possibly one it is connected to right now -- so the refresh
        restores the previous choice.

        AFTER THE WRITE, because it re-reads the file: see the note in
        SaveClusterPanels, which is where this used to run and could only ever
        see the previous contents. }
      TelnetRefreshClusterList;

      FSavedRotatorEndpoint := LiveRotatorEndpointKey(FStore);

      // HERE, not in the two ApplyNow call sites.  The broadcaster's settings
      // and the file must change together: a save that did not reconfigure
      // would leave the operator's new destination stored but not broadcasting
      // until a restart, and "it only works after I restart TR4W" is a bug
      // report nobody can act on.  Configure takes a COPY, so the working copy
      // stays the dialog's.  (The radios need an explicit Activate because
      // restarting them mid-contest is a real cost; a UDP destination has none.)
      UDPBroadcaster.Configure(FUDPConfig);

      (* The WSJT-X server, on the same footing (issue 487). HERE and not from
        the settings' own setters: on or off, port and group are written one
        after another, and the server should open once, with all of them. A port
        that cannot be opened is said on the main window's status line. *)
      if wsjtx <> nil then
         begin
         wsjtx.ApplySettings;
         end;
      (* And the N1MM log listener, on the same page (issue 528). *)
      N1MMLogListenerApply;

      // Rotators rebuilt on save, for the same reason the TCI server is
      // started and stopped here: a library the operator just edited that does
      // not take effect until a restart is a settings screen that lies.
      uRotatorControl.ConfigureRotators(FStore);

      // External loggers, on the same footing (issues 233 and 393): what the
      // loggers already running can take, takes effect now, and a new
      // definition or destination gets its own service (issue 511).  What
      // could not be applied is counted here, shown on the status line, and
      // said to the operator by ApplyNow.  Not for a settings file with no definition
      // library: there is nothing saved to apply, and an empty one would
      // switch the running loggers off.
      if FStore.ExternalLoggers.Present then
         begin
         FLoggersNotApplied :=
            ApplyExternalLoggerConfiguration(FStore.ExternalLoggers);
         if FLoggerGrid <> nil then
            begin
            FLoggerGrid.Refresh;
            if FLoggersNotApplied > 0 then
               begin
               lblLoggerStatus.Caption := UTF8Encode(
                  UnicodeFormat(SLoggerGridSavedNotApplied, [FLoggersNotApplied]));
               end
            else
               begin
               lblLoggerStatus.Caption := UTF8Encode(SLoggerGridHint);
               end;
            end;
         end;

      // The TCI server, on the same footing and for the same reason.  It was
      // originally started only from tr4w.lpr, which reproduced the exact
      // uWSJTX trap this project already knows about: the enable flag was
      // read once at startup, so ticking the box did nothing until the next
      // launch and the operator had no way to tell that from a broken server.
      // A listening socket costs nothing to start or stop, unlike restarting
      // the radios -- which is why THOSE still need an explicit Activate.
      // Debug and MaxTxSeconds live in the store now, not in tr4w.ini, but the
      // server reads them from GLOBALS at the point of use.  Publishing here --
      // in the apply layer rather than in the store -- keeps uRadioConfigStore's
      // uses clause pure RTL so uTestRadioConfigStore can go on linking it
      // standalone.  Unconditional, and before the start/stop below, so a debug
      // flag ticked in the same visit is already in force for the very first
      // message the server logs.
      TR4W_TCI_DEBUG          := FStore.TCIDebug;
      TR4W_TCI_MAX_TX_SECONDS := FStore.TCIMaxTxSeconds;

      if TCIServer <> nil then
         begin
         if FStore.TCIServerEnabled and (not TCIServer.Active) then
            begin
            // 0 in the store means "whatever the server calls default", so the
            // number 50001 is written down in exactly one place.
            tciPort := FStore.TCIPort;
            if tciPort <= 0 then
               begin
               tciPort := TCI_SERVER_DEFAULT_PORT;
               end;

            clashRadio := TCIRadioUsingServerPort(FStore, tciPort,
                                                  DefaultTCIServerPort);
            if clashRadio <> '' then
               begin
               // The server and the operator's own TCI radio want one port on
               // this PC.  The bind could only fail; say why instead.
               ShowMessage(Format(TC_TCISERVERPORTUSEDBYTCIRADIO,
                                  [tciPort, clashRadio, TCI_SERVER_DEFAULT_PORT]));
               end
            else if not TCIServer.Start(tciPort, FStore.TCIBindAll) then
               begin
               // Reported, not swallowed.  A port already in use is the
               // common case and the operator cannot diagnose silence.
               ShowMessage(Format(TC_TCISERVERCOULDOPENPORTDS,
                                  [tciPort, TCIServer.LastError]));
               end;
            end
         else if (not FStore.TCIServerEnabled) and TCIServer.Active then
            begin
            TCIServer.Stop;
            end;
         end;
   except
      // A failed SAVE must be reported, not swallowed: the operator would
      // otherwise close the dialog believing their library was stored.
      on E: Exception do
         begin
         aError := SettingsNotSavedText(StoreFileName, E.Message);
         Result := False;
         end;
   end;
end;

{ ------------------------------------------------------------- refresh ---- }

function TPrefsForm.CurrentProfile: TStationProfile;
begin
   Result := FStore.FindProfile(SelectedTag(cbxProfile));
end;

function TPrefsForm.SelectedRadio: TRadioDefinition;
begin
   Result := nil;
   if lstRadios.ItemIndex >= 0 then
      begin
      Result := FStore.FindRadio(SelectedListTag(lstRadios));
      end;
end;

procedure TPrefsForm.RefreshRadioList;
var
   i: integer;
   keep: string;
   texts, names: array of string;
begin
   { A REFILL, NOT AN EDIT. Clearing and repopulating a control raises its
     change events, and this form answers those by writing the model FROM the
     controls -- so a refill that is not fenced can save a half-built state.
     Guarding here rather than at each call site means a new caller cannot get
     it wrong. }
   BeginLoading;
   try
   (* SORTED BY NAME FOR THE OPERATOR (NY4I, 2026-12-14); the store's order is
     not changed and means nothing -- profiles name their radios, and a row
     carries its radio's name as its tag. So the selection is kept BY NAME:
     a row index would land on another radio once the order moves. *)
   keep := FSelectRadioName;
   FSelectRadioName := '';
   if keep = '' then
      begin
      keep := SelectedListTag(lstRadios);
      end;
   SetLength(texts, FStore.RadioCount);
   SetLength(names, FStore.RadioCount);
   for i := 0 to FStore.RadioCount - 1 do
      begin
      texts[i] := FStore.Radio(i).DisplaySummary;
      names[i] := FStore.Radio(i).Name;
      end;
   FillTaggedListInOrder(lstRadios, texts, names,
                         SortedOrder(names, @CompareNamesNoCase),
                         keep, lstRadios.ItemIndex);
   finally
      EndLoading;
   end;
end;

// aUsedByOtherSlot is the radio the OTHER slot already has.  One physical radio
// cannot be both Radio 1 and Radio 2 -- it is one rig on one port, and putting
// it in both slots makes TR4W open that port twice and poll itself.
//
// SAID IN THE ITEM, not in a dialog afterwards (NY4I 2026-08-08).  The row
// reads "9700-IP (in use as Radio 1)", so the reason is on screen AT THE MOMENT
// OF CHOOSING rather than in a message box after the fact -- and a message box
// that explains a rule the list could have stated is just a longer way of
// saying the same thing, late.
//
// Marked and greyed, NOT removed.  A radio that silently vanished would read as
// a missing definition and send the operator looking for it in the library.
// The TAG stays the bare radio name, so selection still matches by TagString
// and the decorated text never reaches the profile -- the reason this dialog
// selects by tag and never by index.
{ The keyer id behind a CW-output choice, or '' when the choice is a sentinel
  ('CAT', 'NONE') or names no keyer. }
function TPrefsForm.KeyerIdForOutput(const aOutput: string): string;
var
   keyer: TKeyerDefinition;
begin
   Result := '';
   if (Trim(aOutput) = '') or
      SameText(aOutput, CWOUTPUT_CAT) or
      SameText(aOutput, CWOUTPUT_NONE) then
      begin
      Exit;
      end;
   keyer := FKeyerStore.FindKeyer(aOutput);
   if keyer <> nil then
      begin
      Result := keyer.Id;
      end;
end;

{ The name to SHOW for a stored id, or '' when the id names nothing. }
function TPrefsForm.RadioNameForId(const aId: string): string;
var
   radio: TRadioDefinition;
begin
   Result := '';
   radio := FStore.FindRadioById(aId);
   if radio <> nil then
      begin
      Result := radio.Name;
      end;
end;

procedure TPrefsForm.FillRadioNameCombo(const aCombo: TSearchBox;
                                        const aSelected, aUsedByOtherSlot,
                                        aOtherSlotLabel: string);
var
   i: integer;
   id, name, shown: string;
begin
   { THE TAG IS THE RADIO'S ID, the caption is its name. A profile references
     by id, so the control has to hand one back -- and the operator still picks
     a radio by the name they gave it. aSelected and aUsedByOtherSlot are ids
     for the same reason. }
   ClearComboItems(aCombo);
   AddComboItem(aCombo, TC_PREFS_NONE, '');
   for i := 0 to FStore.RadioCount - 1 do
      begin
      id    := FStore.Radio(i).Id;
      name  := FStore.Radio(i).Name;
      shown := name;

      // The exception is THIS slot's own current value.  A profile written
      // before this rule can legitimately hold the same radio twice, and
      // marking the very item the combo has to display would leave the control
      // showing a decorated name -- hiding the conflict instead of showing it.
      if (aUsedByOtherSlot <> '') and
         SameText(id, aUsedByOtherSlot) and
         (not SameText(id, aSelected)) then
         begin
         // THE ROW STILL SAYS SO, IT IS JUST NOT GREYED.  FMX let an item be
         // Enabled := False; an LCL combo holds plain strings and has no
         // per-item enable.  No enforcement is lost: FMX's greying never
         // enforced anything either -- ItemByPoint tests only Visible, so a
         // greyed item was still selectable, and the actual refusal has always
         // lived in the OnChange handler.  What is lost is the visual cue, and
         // the caption carries that (TC_PREFS_RADIOINUSE names the other slot).
         shown := Format(TC_PREFS_RADIOINUSE, [name, aOtherSlotLabel]);
         AddComboItem(aCombo, shown, id);
         Continue;
         end;

      AddComboItem(aCombo, shown, id);
      end;
   SelectByTag(aCombo, aSelected);
end;

// The CW output for a profile slot is A CHOICE OF THE CONFIGURED KEYING
// METHODS (NY4I, 2026-08-07) -- not a raw COM port.  This used to offer every
// port on the machine plus 'CW by CAT', which asked the operator to remember
// which port had a keyer on it and to re-answer that question in every profile.
// Now a keyer is DEFINED once in the keyer library and REFERENCED here by name,
// exactly as a radio is.
// THE RADIO IS NAMED BY ID, NOT BY DISPLAY NAME.  A radio's id is a GUID and
// its name is an operator-chosen label, so the two can never coincide -- and
// both the radio combo's item tag and the profile's Radio1Id/Radio2Id already
// hold the id.  This routine alone wanted a name, and the interactive path
// (OnRadioComboChanged) passed it the combo tag, which is an id: FindRadio is
// a name-only lookup, so it returned nil, the whole radio-relative block was
// skipped, and neither 'CW by CAT' nor the radio keyer port was offered.  It
// failed silently and only when the operator CHANGED a radio -- loading a
// saved profile converted the id first and worked, which is what made it look
// like the IC-7100 lacked a capability it declares (NY4I, 2026-08-31).
procedure TPrefsForm.FillCWOutputCombo(const aCombo: TSearchBox;
                                       const aSelected, aRadioId: string);
var
   i: integer;
   radio: TRadioDefinition;
   offered: string;
begin
   ClearComboItems(aCombo);
   AddComboItem(aCombo, TC_PREFS_NONE, CWOUTPUT_NONE);

   // The two RADIO-RELATIVE choices, offered only when the slot's radio can
   // actually provide them.  Both are properties of that radio, not devices --
   // see uKeyerConfigStore's header for where the line falls.
   radio := nil;
   if Trim(aRadioId) <> '' then
      begin
      radio := FStore.FindRadioById(aRadioId);
      end;

   { OBSERVABLE FOR THE UI HARNESS.  An id that fails to resolve is the exact
     signature of the name-versus-id defect this routine had, and nothing
     reported it: the combo simply came up short two entries.  The harness
     asserts on UNRESOLVED, so the defect cannot return silently. }

   if logger.IsDebugEnabled then
      begin
      if (Trim(aRadioId) <> '') and (radio = nil) then
         begin
         logger.Debug('[Prefs] CW output combo: radio id=%s UNRESOLVED', [aRadioId]);
         end
      else if radio <> nil then
         begin
         { declaresCAT comes from the SAME call the combo uses to decide, so the
           harness asserts an internal invariant rather than re-encoding which
           radios can key over CAT -- a second copy of that list would drift. }

         logger.Debug('[Prefs] CW output combo: radio id=%s resolved name=%s registryId=%s declaresCAT=%s',
                      [aRadioId, radio.Name, radio.RegistryId,
                       BoolToStr(SupportsForId(radio.RegistryId, rcCWByCAT), True)]);
         end;
      end;

   if radio <> nil then
      begin
      // ASKED BY REGISTRY ID, not by model enum.  A string-id radio (TCI) has
      // no enum member, so the enum-keyed CapabilitiesFor answers False to
      // everything -- which is precisely how TCI once ended up with no CW at
      // all.  SupportsForId handles both.
      if SupportsForId(radio.RegistryId, rcCWByCAT) then
         begin
         AddComboItem(aCombo, 'CW by CAT', CWOUT_CAT);
         end;

      if (Trim(radio.KeyerOutputPort) <> '') and
         (not SameText(radio.KeyerOutputPort, PORT_NONE)) then
         begin
         (* The device name without its folder: '/dev/cu.usbserial-51100' in
           full did not fit the closed box on a Mac. 'COM6' has no folder. *)
         AddComboItem(aCombo,
                      Format('Radio keyer port (%s)',
                             [ExtractFileName(ShownDeviceName(radio.KeyerOutputPort))]),
                      CWOUT_RADIOPORT);
         end;
      end;

   (* Then every DEVICE in the keyer library, by its name alone: with the port after it
     the closed box cut off a Mac name (NY4I, 2026-12-25). Two keyers cannot share a
     name, and the port is in the list of CW keying devices. *)
   for i := 0 to FKeyerStore.KeyerCount - 1 do
      begin
      AddComboItem(aCombo,
                   FKeyerStore.Keyer(i).Name,
                   FKeyerStore.Keyer(i).Name);
      end;

   // A stored value that matches nothing on offer is SHOWN, not silently
   // dropped: a profile written before the keyer library holds a raw port like
   // 'SERIAL 3', and CW by CAT stays visible even if the operator has just
   // switched the slot to a radio that cannot do it.  Snapping the profile to
   // '(none)' behind their back would lose a setting they never changed.
   if (Trim(aSelected) <> '') and
      (not SameText(aSelected, CWOUTPUT_NONE)) and
      (not HasTag(aCombo, aSelected)) then
      begin
      AddComboItem(aCombo, Format('%s (not available for this radio)', [aSelected]), aSelected);
      end;

   SelectByTag(aCombo, aSelected);



   { The tags actually on offer, so the harness can assert that a radio
     declaring rcCWByCAT is given the CAT choice. }

   if logger.IsDebugEnabled then
      begin
      offered := '';
      for i := 0 to aCombo.Items.Count - 1 do
         begin
         if offered <> '' then
            begin
            offered := offered + ',';
            end;
         offered := offered + aCombo.Items[i];
         end;
      logger.Debug('[Prefs] CW output combo: offering [%s]', [offered]);
      end;
end;

{ THE MIRROR, NOT THE REFERENCE -- since keyers gained ids, a profile written
  by this build already points at the right device and this changes nothing it
  depends on. It stays for two reasons: the name is what the file and the combo
  show, so it must not go stale; and a profile written BEFORE keyer ids has no
  id yet and is still resolved by name until it is next saved. }
procedure TPrefsForm.RenameKeyerInProfiles(const aOldName, aNewName: string);
var
   i: integer;
   prof: TStationProfile;
begin
   for i := 0 to FStore.ProfileCount - 1 do
      begin
      prof := FStore.Profile(i);
      if SameText(prof.CWOutput1, aOldName) then
         begin
         prof.CWOutput1 := aNewName;
         end;
      if SameText(prof.CWOutput2, aOldName) then
         begin
         prof.CWOutput2 := aNewName;
         end;
      end;
end;

function TPrefsForm.ProfilesUsingKeyer(const aName: string): string;
var
   i: integer;
   prof: TStationProfile;
begin
   Result := '';
   for i := 0 to FStore.ProfileCount - 1 do
      begin
      prof := FStore.Profile(i);
      if SameText(prof.CWOutput1, aName) or SameText(prof.CWOutput2, aName) then
         begin
         if Result <> '' then
            begin
            Result := Result + ', ';
            end;
         Result := Result + prof.Name;
         end;
      end;
end;

procedure TPrefsForm.RefreshKeyerList;
var
   i, keep: integer;
begin
   { A REFILL, NOT AN EDIT. Clearing and repopulating a control raises its
     change events, and this form answers those by writing the model FROM the
     controls -- so a refill that is not fenced can save a half-built state.
     Guarding here rather than at each call site means a new caller cannot get
     it wrong. }
   BeginLoading;
   try
   keep := lstKeyers.ItemIndex;
   ClearListItems(lstKeyers);
   for i := 0 to FKeyerStore.KeyerCount - 1 do
      begin
      AddListItem(lstKeyers, FKeyerStore.Keyer(i).DisplaySummary,
                  FKeyerStore.Keyer(i).Name);
      end;
   (* ONE IS ALWAYS SELECTED when there is one: Edit with no row did nothing and
     said nothing (NY4I, 2026-12-24). *)
   if (keep < 0) or (keep >= lstKeyers.Items.Count) then
      begin
      keep := 0;
      end;
   if lstKeyers.Items.Count > 0 then
      begin
      lstKeyers.ItemIndex := keep;
      end;
   finally
      EndLoading;
   end;
end;

function TPrefsForm.SelectedKeyer: TKeyerDefinition;
begin
   Result := nil;
   if (lstKeyers.ItemIndex >= 0) and (lstKeyers.ItemIndex < lstKeyers.Items.Count) then
      begin
      Result := FKeyerStore.FindKeyer(SelectedListTag(lstKeyers));
      end;
end;

procedure TPrefsForm.btnAddKeyerClick(Sender: TObject);
begin
   if not ReleaseShowingEditor(FKeyerEditor) then
      begin
      Exit;
      end;
   if FKeyerEditor = nil then
      begin
      FKeyerEditor := TfrmKeyerEdit.Create(Self);
      KeepAbovePreferences(FKeyerEditor);
      end;

   FKeyerEditIsNew  := True;
   FKeyerEditTarget := nil;
   FreeAndNil(FKeyerEditClone);
   FKeyerEditClone := TKeyerDefinition.Create;
   FKeyerEditClone.Name := FKeyerStore.UniqueKeyerName(SDefaultKeyerName);
   FKeyerEditor.PortNote := KeyerPortNote;
   FKeyerEditor.EditKeyer(FKeyerEditClone, KeyerEditorDone);
end;

procedure TPrefsForm.btnEditKeyerClick(Sender: TObject);
begin
   EditSelectedKeyer;
end;

procedure TPrefsForm.EditSelectedKeyer;
var
   target: TKeyerDefinition;
begin
   if not ReleaseShowingEditor(FKeyerEditor) then
      begin
      Exit;
      end;
   target := SelectedKeyer;
   if target = nil then
      begin
      Exit;
      end;

   if FKeyerEditor = nil then
      begin
      FKeyerEditor := TfrmKeyerEdit.Create(Self);
      KeepAbovePreferences(FKeyerEditor);
      end;

   // The editor works on a CLONE, so Cancel costs nothing -- the same rule the
   // radio editor follows and the reason opening a dialog cannot alter a
   // configuration by having been looked at.
   FKeyerEditIsNew  := False;
   FKeyerEditTarget := target;
   FreeAndNil(FKeyerEditClone);
   FKeyerEditClone := target.Clone;
   FKeyerEditor.PortNote := KeyerPortNote;
   FKeyerEditor.EditKeyer(FKeyerEditClone, KeyerEditorDone);
end;

function TPrefsForm.KeyerPortNote(const aPort: string): string;
begin
   Result := DescribePortUsers(FStore, FKeyerStore, aPort, FKeyerEditClone.Id);
end;

procedure TPrefsForm.KeyerEditorDone(const aAccepted: boolean);
var
   err: string;
begin
   if not aAccepted then
      begin
      FreeAndNil(FKeyerEditClone);
      Exit;
      end;

   if FKeyerEditIsNew then
      begin
      if FKeyerStore.FindKeyer(FKeyerEditClone.Name) <> nil then
         begin
         ShowMessage(Format(TC_KEYERNAMEDSALREADYEXISTS, [FKeyerEditClone.Name]));
         Exit;
         end;
      FKeyerStore.AddKeyer(FKeyerEditClone.Name, FKeyerEditClone.Kind).Assign(FKeyerEditClone);
      FreeAndNil(FKeyerEditClone);
      end
   else
      begin
      // A RENAME has to fix the profiles that reference this keyer by name,
      // otherwise the reference dangles and the slot silently keys nothing.
      if not SameText(FKeyerEditTarget.Name, FKeyerEditClone.Name) then
         begin
         if not FKeyerStore.RenameKeyer(FKeyerEditTarget.Name, FKeyerEditClone.Name, err) then
            begin
            ShowMessage(err);
            Exit;
            end;
         RenameKeyerInProfiles(FKeyerEditTarget.Name, FKeyerEditClone.Name);
         end;
      FKeyerEditTarget.Assign(FKeyerEditClone);
      FreeAndNil(FKeyerEditClone);
      end;

   Dirty := True;
   RefreshLibraries;
end;

procedure TPrefsForm.btnDuplicateKeyerClick(Sender: TObject);
var
   source: TKeyerDefinition;
begin
   source := SelectedKeyer;
   if source = nil then
      begin
      Exit;
      end;

   FKeyerStore.DuplicateKeyer(source);
   Dirty := True;
   RefreshLibraries;
end;

procedure TPrefsForm.btnRemoveKeyerClick(Sender: TObject);
var
   target: TKeyerDefinition;
   used: string;
begin
   target := SelectedKeyer;
   if target = nil then
      begin
      Exit;
      end;

   // REFUSED while a profile still names it, exactly as a referenced radio is.
   // Deleting it and leaving the reference behind would give that slot no CW
   // with nothing on screen to explain why.
   used := ProfilesUsingKeyer(target.Name);
   if used <> '' then
      begin
      ShowMessage(Format(TC_SSTILLUSEDBYS, [target.Name, used]));
      Exit;
      end;

   if MessageDlg(Format(TC_PREFS_CONFIRMREMOVE, [target.Name]),
                 TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
      begin
      Exit;
      end;

   FKeyerStore.RemoveKeyer(target.Name);
   Dirty := True;
   RefreshLibraries;
end;

procedure TPrefsForm.lstKeyersDblClick(Sender: TObject);
begin
   EditSelectedKeyer;
end;

procedure TPrefsForm.RefreshProfileCombo;
var
   i: integer;
   keep: string;
   names: array of string;
begin
   { A REFILL, NOT AN EDIT -- and it has to say so itself, because every caller
     would otherwise have to remember.

     Clear and the SelectByTag below both raise OnChange, and OnChange runs
     CaptureProfileFields, which writes the profile's radio ids FROM THE COMBO
     BOXES. Mid-refill those are not in a state worth saving, so a profile could
     be written back with empty slots. That is what renaming a profile did:
     "renaming a profile clears out the radios defined in the combo boxes"
     (NY4I, 2026-08-28) -- the same shape as the radio rename fixed in
     ab2a9b8d, one level up. }
   BeginLoading;
   try
   keep := SelectedTag(cbxProfile);
   if keep = '' then
      begin
      keep := FStore.ActiveProfileName;
      end;

   (* SORTED BY NAME FOR THE OPERATOR (NY4I, 2026-12-14). The store's order is
     not changed and means nothing: the active profile is kept by NAME
     (ActiveProfileName) and so is this combo's selection. *)
   SetLength(names, FStore.ProfileCount);
   for i := 0 to FStore.ProfileCount - 1 do
      begin
      names[i] := FStore.Profile(i).Name;
      end;
   FillTaggedComboInOrder(cbxProfile, names, names,
                          SortedOrder(names, @CompareNamesNoCase), keep);
   if logger.IsDebugEnabled then
      begin
      logger.Debug('[Prefs] profile combo rebuilt: %d profile(s), keep="%s" ' +
                   '-> ItemIndex=%d, SelectedTag="%s"',
                   [FStore.ProfileCount, keep, cbxProfile.ItemIndex,
                    SelectedTag(cbxProfile)]);
      end;
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.RefreshProfileFields;
var
   prof: TStationProfile;
begin
   // Loading guards the OnChange handlers: filling a combo fires OnChange, and
   // without this the act of DISPLAYING a profile would write the previous
   // profile's values into it.
   BeginLoading;
   try
      prof := CurrentProfile;

      { NO CURRENT PROFILE, BUT PROFILES EXIST, IS A TRANSIENT -- NOT AN ANSWER.

        THIS is what emptied the combos when a profile was renamed, and it took
        three wrong fixes to find because it clears the DISPLAY without touching
        the model: the log showed both slots filled correctly (ItemIndex 3 and
        7), no capture ever cleared them, and the rename produced no fill at all
        -- because it came through here instead.

        CurrentProfile resolves the profile combo's selection, and immediately
        after a rename that selection can name a profile that no longer exists
        under that name. The honest answer then is "ask again", not "there is no
        profile": fall back to the active one, or the first, and only truly
        empty the panel when the store really has none.

        NY4I, three times: "renaming a profile clears out the radios defined in
        the combo boxes." }
      if (prof = nil) and (FStore.ProfileCount > 0) then
         begin
         prof := FStore.FindProfile(FStore.ActiveProfileName);
         if prof = nil then
            begin
            prof := FStore.Profile(0);
            end;
         if logger.IsDebugEnabled then
            begin
            logger.Debug('[Prefs] no profile for combo tag %s -- falling back to "%s"',
                         [SelectedTag(cbxProfile), prof.Name]);
            end;
         SelectByTag(cbxProfile, prof.Name);
         end;

      if prof = nil then
         begin
         FillRadioNameCombo(cbxRadio1, '', '', '');
         FillRadioNameCombo(cbxRadio2, '', '', '');
         FillCWOutputCombo(cbxCW1, CWOUTPUT_NONE, '');
         FillCWOutputCombo(cbxCW2, CWOUTPUT_NONE, '');
         chkSpeedSync1.Checked := False;
         chkSpeedSync2.Checked := False;
         chkSO2R.Checked  := False;
         (* No profile connects at startup -- ProfileConnectsAtStartup -- and
           there is nothing here to change, so say so and offer nothing. *)
         chkAutoConnect.Checked := True;
         chkAutoConnect.Enabled := False;
         end
      else
         begin
         FillRadioNameCombo(cbxRadio1, prof.Radio1Id, prof.Radio2Id, TC_PREFS_RADIO2);
         FillRadioNameCombo(cbxRadio2, prof.Radio2Id, prof.Radio1Id, TC_PREFS_RADIO1);
         if logger.IsDebugEnabled then
            begin
            logger.Debug('[Prefs] filled "%s": r1 id=%s -> ItemIndex=%d, r2 id=%s -> ItemIndex=%d',
                         [prof.Name, prof.Radio1Id, cbxRadio1.ItemIndex,
                          prof.Radio2Id, cbxRadio2.ItemIndex]);
            end;
         FillCWOutputCombo(cbxCW1, prof.CWOutput1, prof.Radio1Id);
         FillCWOutputCombo(cbxCW2, prof.CWOutput2, prof.Radio2Id);
         chkSpeedSync1.Checked := prof.SpeedSync1;
         chkSpeedSync2.Checked := prof.SpeedSync2;
         chkSO2R.Checked  := prof.TwoRadioMode;
         chkAutoConnect.Checked := prof.ConnectAtStartup;
         chkAutoConnect.Enabled := True;
         end;

      if FStore.ActiveProfileName <> '' then
         begin
         lblActive.Caption := TC_PREFS_ACTIVELABEL + FStore.ActiveProfileName;
         end
      else
         begin
         lblActive.Caption := TC_PREFS_ACTIVELABEL + TC_PREFS_NONE;
         end;
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.RefreshSettingPages;
begin
   (* Filling a box is not editing it. *)
   BeginLoading;
   try
      // RESTARTED HERE.  FTiming is a field, so between one refresh and the next
      // it keeps running -- and the first phase logged afterwards then reports
      // however long the operator sat looking at the window.  It read a
      // convincing "profile combos 4138 ms" that way on the first run, which is
      // exactly the sort of number that sends someone optimising nothing.
      FTiming := TStopwatch.StartNew;

      // BEFORE THE FIRST PANEL LOADS, not with the bindings.  BuildBindings runs
      // AFTER the hand-written panels, so clearing there threw away the very
      // snapshot they had just taken and every one of their settings looked
      // dirty -- which is the clobber this exists to stop.
      if FLoaded = nil then
         begin
         FLoaded := TStringList.Create;
         end;
      FLoaded.Clear;

      LoadStationPanel;
      LogPhase(FTiming, '  Station');
      LoadExternalSoftwarePanels;
      LoadHardwarePanel;
      LogPhase(FTiming, '  External software');
      LoadClusterPanels;
      LogPhase(FTiming, '  Cluster panels');
      LoadRemainingPanels;
      LogPhase(FTiming, '  Remaining panels');
      LoadRotatorList;
      LogPhase(FTiming, '  Rotators (COM enum)');
      LoadAntennaList;
      LoadClusterList;
      LogPhase(FTiming, '  Cluster list (DAT)');
      BuildBindings;
      FBindings.LoadAll;
      (* An unchanged box raises no OnChange, so asked for here too. *)
      ShowTwoRadioEnables;
      ShowDigitalEngineEnables;
      ShowHamScorePlainHttpNote;
      ShowScoreVerifyNote;
      LogPhase(FTiming, '  Bindings');
      LoadTCIPanel;
      LoadLoggingPanel;
      LogPhase(FTiming, '  TCI + Logging');
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.RefreshLibraries;
begin
   (* Start-up has done this for the file; not for a library just read from an
     old ini. *)
   FStore.StateTwoRadioModeWhereMissing(StationTwoRadioMode);

   { THE WHOLE SEQUENCE IS A REFILL, so nothing in it may be mistaken for the
     operator editing something.

     RefreshProfileFields already guarded itself, and that was not enough: the
     refills BEFORE it -- the radio list, the keyer list, the profile combo --
     each fire their own OnChange, and CaptureProfileFields answers those by
     writing prof.Radio1Name/Radio2Name FROM THE COMBO BOXES. During RefreshAll
     those combos still hold the previous state, so a model change made just
     before it could be written straight back out.

     That is how renaming a radio emptied the ACTIVE profile's second radio
     (NY4I, 2026-08-28). RenameRadio had correctly updated every profile --
     measured in his settings/tr4w.json, where the non-active profile "K4Z/K3"
     kept radio1 = "K40" while the active "K4D/K4Z" had lost its radio2 key
     entirely. Only the active one is written back from controls, which is
     exactly the one that lost it, and the next apply then reported the profile
     referring to a radio that no longer existed.

     BeginLoading counts depth, so the inner guards still work. }
   BeginLoading;
   try
      RefreshRadioList;
      RefreshKeyerList;
      RefreshProfileCombo;
      RefreshProfileFields;
      RefreshUDPList;
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.RefreshAll;
begin
   RefreshLibraries;
   RefreshSettingPages;
end;

// "Save" is the only button whose effect is invisible: nothing on screen moves
// when it is pressed, so it reads as a no-op and the whole Save / Save-and-close
// / Cancel set starts to look redundant (NY4I, 2026-08-08).  Greying it when
// there is nothing to commit gives it a visible meaning -- enabled says "there
// are unsaved changes", greyed says "everything here is on disk".
{ ------------------------------------------------- the blanket dirty flag --- }

// WHY THIS IS ATTACHED IN CODE and not ninety designer assignments.
//
// Marking the form dirty is a CROSS-CUTTING concern: every control does the
// same thing, so ninety identical one-line handlers would be ninety chances to
// forget the ninety-first.  It had already gone wrong -- on 2026-08-11 exactly
// 100 of the 147 interactive controls on this form had no event at all, so
// Save stayed greyed while the operator typed and, worse, closing with the X
// discarded the work WITHOUT the unsaved-changes prompt, because that prompt is
// gated on FDirty (NY4I).
//
// Attaching by a walk means a control dropped on this form in the designer
// tomorrow is covered without anyone remembering this file exists.  That is the
// property worth having; a table of control names would rot the same way.
//
// NOT the same thing as an event handler with behaviour.  The house rule --
// one named handler per control, never branch on Sender -- is about handlers
// that DO something specific; this one does the identical thing for every
// control and never asks who Sender is.
//
// EXISTING HANDLERS ARE NEVER REPLACED.  A control the designer already wired
// keeps its handler, which is responsible for its own Dirty (the cluster and
// rotator captures set it centrally, in Capture*Selected).
procedure TPrefsForm.MarkDirty(Sender: TObject);
begin
   // Loading is not editing.  Without this, populating the form would arm the
   // unsaved-changes prompt on a window nobody has touched -- and DiscardChanges
   // would leave the form dirty immediately after discarding.
   if Loading then
      begin
      Exit;
      end;

   Dirty := True;
end;

procedure TPrefsForm.HookDirtyMarker(const aControl: TWinControl);
begin
   // OnChange for edits.  Under FMX this had to be OnChangeTracking, because
   // there OnChange fired on the validate/commit path -- effectively when the
   // field was left -- and a Save button that only un-greys once you tab out
   // reads as a bug.  The LCL has no OnChangeTracking and does not need one:
   // TCustomEdit.Change is raised from the widgetset's EN_CHANGE, so OnChange
   // IS the per-keystroke event here.  Read from StdCtrls, not assumed.
   if aControl is TCustomEdit then
      begin
      if not Assigned(TCustomEdit(aControl).OnChange) then
         begin
         TCustomEdit(aControl).OnChange := MarkDirty;
         end;
      Exit;
      end;

   (* EVERY DROP-DOWN HERE (issue 519). Its OnChange is a choice, so searching
     in the list and leaving it does not mark the page dirty. *)
   if aControl is TSearchBox then
      begin
      if not Assigned(TSearchBox(aControl).OnChange) then
         begin
         TSearchBox(aControl).OnChange := MarkDirty;
         end;
      Exit;
      end;

   if aControl is TCheckBox then
      begin
      if not Assigned(TCheckBox(aControl).OnChange) then
         begin
         TCheckBox(aControl).OnChange := MarkDirty;
         end;
      Exit;
      end;

   if aControl is TRadioButton then
      begin
      if not Assigned(TRadioButton(aControl).OnChange) then
         begin
         TRadioButton(aControl).OnChange := MarkDirty;
         end;
      Exit;
      end;

   // DELIBERATELY NOT LISTS OR THE TREE.  Selecting a different cluster, keyer
   // or nav section is navigation, not an edit; marking those dirty would make
   // simply LOOKING at the window prompt to save on the way out, which trains
   // the operator to dismiss the prompt that matters.
   //
   // ADDING A CONTROL TYPE: add an arm here.  Missing one costs a greyed Save
   // button, not data -- the Save* routines read their controls directly at save
   // time -- but it is still the silent-gap shape this whole change is about.
end;

procedure TPrefsForm.HookDirtyMarkers(const aRoot: TWinControl);
var
   i: integer;
begin
   if aRoot = nil then
      begin
      Exit;
      end;

   for i := 0 to aRoot.ControlCount - 1 do
      begin
      // GUARDED, unlike the FMX original: there every child was a TFmxObject,
      // but an LCL container also holds TGraphicControls (labels, shapes) which
      // are not TWinControl and carry none of the events hooked below.
      if aRoot.Controls[i] is TWinControl then
         begin
         HookDirtyMarker(TWinControl(aRoot.Controls[i]));
         // Recursive: every control on this form is nested at least two deep,
         // inside its section panel inside layContent.
         HookDirtyMarkers(TWinControl(aRoot.Controls[i]));
         end;
      end;
end;

function TPrefsForm.GetLoading: boolean;
begin
   Result := FLoadingDepth > 0;
end;

procedure TPrefsForm.BeginLoading;
begin
   Inc(FLoadingDepth);
end;

procedure TPrefsForm.EndLoading;
begin
   if FLoadingDepth > 0 then
      begin
      Dec(FLoadingDepth);
      end;
end;

procedure TPrefsForm.SetDirty(const aValue: boolean);
begin
   FDirty := aValue;
   ShowUnsavedWork;
end;

function TPrefsForm.HasUnsavedWork: boolean;
begin
   Result := FDirty or (not SpecialCallTypedIsStored);
end;

procedure TPrefsForm.ShowUnsavedWork;
begin
   if btnApply <> nil then
      begin
      btnApply.Enabled := HasUnsavedWork;
      end;
end;

(* THE STATION PROFILE, TCI AND LOGGING CONTROLS INTO THIS FORM'S OWN STORE, and
  nothing else (issue 529, NY4I: "Why would we send anything until we save").

  It used to write every page's settings into the running program as well. It
  runs when a control on the Station Profile page changes, so a tick there put
  into force whatever had been typed anywhere else, half-typed or not, and Cancel
  did not take it back. The running program is written by ApplyNow alone. *)
procedure TPrefsForm.CaptureProfileFields;
var
   prof: TStationProfile;
begin
   if Loading then
      begin
      Exit;
      end;

   SaveTCIPanel;
   SaveLoggingPanel;

   prof := CurrentProfile;
   if prof = nil then
      begin
      Exit;
      end;

   { AN EMPTY CONTROL IS NOT AN ANSWER.

     Everything above this line has been a fence around WHEN this runs, and
     renaming a profile still emptied both radio slots (NY4I, 2026-08-28, after
     the fences went in). So state the rule the fences were only approximating:
     a combo with no items in it has not been filled yet, and a control that
     has not been filled cannot be the authority for a stored value. Writing
     SelectedTag from one turns "I do not know yet" into "the operator chose
     nothing", which is how a rename erased two radios.

     This is deliberately about ITEMS, not about the selection. A filled combo
     sitting on its "None" row IS an answer and must still be honoured -- that
     is how a slot gets cleared on purpose. }
   { One line when it matters, so a third report can be diagnosed from a log
     instead of a guess: this has now been chased through two orderings. }
   if logger.IsDebugEnabled and
      ((cbxRadio1.Items.Count = 0) or (cbxRadio2.Items.Count = 0)) then
      begin
      logger.Debug('[Prefs] capture SKIPPED for %s -- radio combos hold %d/%d items',
                   [prof.Name, cbxRadio1.Items.Count, cbxRadio2.Items.Count]);
      end;

   { LOG THE HARMFUL EVENT ITSELF, not its neighbourhood. Two fences and an
     emptiness rule have all failed to stop a rename clearing both slots, and
     the SKIPPED line above never fired -- so the combos DO hold items and the
     selection is what is wrong. This says so, with everything needed to tell
     which: the profile, what is being overwritten, the item count and the
     selected index. }
   if logger.IsDebugEnabled then
      begin
      if (prof.Radio1Id <> '') and (SelectedTag(cbxRadio1) = '') then
         begin
         logger.Warn('[Prefs] CLEARING radio1 of "%s" (was %s); combo has %d item(s), ItemIndex=%d',
                     [prof.Name, prof.Radio1Name, cbxRadio1.Items.Count, cbxRadio1.ItemIndex]);
         end;
      if (prof.Radio2Id <> '') and (SelectedTag(cbxRadio2) = '') then
         begin
         logger.Warn('[Prefs] CLEARING radio2 of "%s" (was %s); combo has %d item(s), ItemIndex=%d',
                     [prof.Name, prof.Radio2Name, cbxRadio2.Items.Count, cbxRadio2.ItemIndex]);
         end;
      end;

   if cbxRadio1.Items.Count > 0 then
      begin
      prof.Radio1Id   := SelectedTag(cbxRadio1);
      prof.Radio1Name := RadioNameForId(prof.Radio1Id);
      end;
   if cbxRadio2.Items.Count > 0 then
      begin
      prof.Radio2Id   := SelectedTag(cbxRadio2);
      prof.Radio2Name := RadioNameForId(prof.Radio2Id);
      end;

   { THE CHOICE AND ITS ID TOGETHER. CWOutput carries 'CAT' or 'NONE' as
     itself and a keyer as its NAME; the id beside it is the reference and is
     empty for the two sentinels. Stamped here so a profile written by this
     build survives a keyer rename, and so an older profile picks one up the
     first time it is touched. }
   if cbxCW1.Items.Count > 0 then
      begin
      prof.CWOutput1   := SelectedTag(cbxCW1);
      prof.CWOutput1Id := KeyerIdForOutput(prof.CWOutput1);
      end;
   if cbxCW2.Items.Count > 0 then
      begin
      prof.CWOutput2   := SelectedTag(cbxCW2);
      prof.CWOutput2Id := KeyerIdForOutput(prof.CWOutput2);
      end;
   prof.SpeedSync1  := chkSpeedSync1.Checked;
   prof.SpeedSync2  := chkSpeedSync2.Checked;
   prof.TwoRadioMode := chkSO2R.Checked;
   prof.ConnectAtStartup := chkAutoConnect.Checked;

   Dirty := True;
end;

{ -------------------------------------------------------------- events ---- }

{ ============================================================== SEARCH ===== }

const
   (* What the keyer library answers to besides its caption (issue 264).
     Product names, not prose: the same in every language, so they are NOT a
     resourcestring a translation could drop.  'WK' is the WinKeyer's own
     abbreviation, and is not a substring of "WinKeyer". *)
   KEYER_SEARCH_DEVICE_WORDS = 'WinKeyer WinKey WK YCCC SO2R+ keyer CW keying device';

   (* What the radio list answers to in English whatever the UI language
     (issue 485), for the reason KEYER_SEARCH_DEVICE_WORDS is a constant: the
     operator who learned these names in English still finds them under a
     translation.  DTR and RTS are signal names and are never translated. *)
   RADIO_EDITOR_SEARCH_WORDS = 'Poll this radio poll rate keyer port DTR RTS';
   (* The special calls list, beside its caption: the names of the two windows
     that mark the calls. *)
   SPECIAL_CALLS_SEARCH_WORDS = 'BAND MAP SPECIAL CALLS DX cluster';

function TPrefsForm.SelectPage(const aTag: NativeInt): boolean;
var
   navItem: TTreeNode;
begin
   // THROUGH THE TREE, not by showing the panel directly.  Assigning Selected
   // fires tvNavChange, which is the one place that decides which panel is
   // visible -- setting a panel's Visible here would leave the tree disagreeing
   // with the screen.  Same reasoning as FocusControlOnItsSection.
   Result := False;
   navItem := NavItemForTag(aTag);
   if navItem = nil then
      begin
      logger.Warn('[Prefs] no navigation item with tag %d', [aTag]);
      Exit;
      end;

   navItem.Selected := True;
   Result := True;
end;

procedure TPrefsForm.SelectExternalLogger(const aId: string);
begin
   EnsureLoggerGrid;
   if FStore.ExternalLoggers.Find(aId) <> nil then
      begin
      FLoggerGrid.Refresh(aId);
      end;
end;

function TPrefsForm.NavItemForTag(const aTag: NativeInt): TTreeNode;
var
   i: integer;
begin
   // tvNav.Items walks the WHOLE tree, children included -- the sections that
   // matter most here (WSJT-X, External Logger, MMTTY) are children of External
   // Software, and a top-level-only loop would silently never find them.
   Result := nil;
   for i := 0 to tvNav.Items.Count - 1 do
      begin
      if NavTagOf(tvNav.Items[i]) = aTag then
         begin
         Result := tvNav.Items[i];
         Exit;
         end;
      end;
end;

function TPrefsForm.SectionPanelFor(const aControl: TWinControl): TControl;
var
   c: TControl;
begin
   // Walk up to the child OF layContent -- that is the section panel, and it
   // carries the same Tag as its nav item. No table and no case statement,
   // exactly as tvNavChange works, so a section added in the designer is found
   // here automatically.
   Result := nil;
   c := aControl;
   while (c <> nil) and (c.Parent <> nil) do
      begin
      if c.Parent = layContent then
         begin
         Result := c;
         Exit;
         end;
      c := c.Parent;
      end;
end;

{ ------------------------------------------------- generated sections ----- }

// One generated panel per key prefix. Called from the constructor, after
// BuildNavTree so the nav items exist and before LoadStore so the bindings are
// in place when values are read.
//
(* PLACEMENT, in two rules and in this order: a setting TPrefsPlacements names
  goes on that page; any other goes where its key prefix puts it (a setting
  registered as `contest.foo` lands on the Contest page).  The table exists so a
  control can move without its stored key moving (issue 235). *)
procedure TPrefsForm.BuildGeneratedSections;
var
   total, i: integer;
   host: TPanel;
   box: TScrollBox;
   boxY: integer;
begin
   // A pending search focus must not outlive the controls it names.
   if FFocusTimer <> nil then
      begin
      FFocusTimer.Enabled := False;
      end;
   FPendingFocus := nil;

   // IDEMPOTENT, because BuildBindings runs again every time the form reloads --
   // Cancel is the obvious one. Without this the second pass tried to create
   // `gen_contest_autoQslInterval` a second time and the LCL raised
   // "Duplicate name" over a half-built page (2026-08-16).
   //
   // Containers only. Freeing a scroll box frees the labels and controls inside
   // it; freeing those separately afterwards would be a double free.
   logger.Debug('[Prefs] BuildGeneratedSections: freeing %d previous root(s)',
                [Length(FGeneratedRoots)]);
   for i := High(FGeneratedRoots) downto Low(FGeneratedRoots) do
      begin
      FGeneratedRoots[i].Free;
      end;
   SetLength(FGeneratedRoots, 0);

   // The colors grid was a child of one of those scroll boxes and has just been
   // freed with it.  Left dangling, LoadColorRows would write into freed memory
   // the next time a page was shown.
   FColorGrid := nil;
   SetLength(FCabrilloBoxes, 0);
   SetLength(FCabrilloTags, 0);
   SetLength(FCabrilloLoaded, 0);
   FSpecialCallBox := nil;
   FSpecialNoteBox := nil;
   FSpecialGrid := nil;
   FSpecialMessage := nil;

   // Their index entries went with them. Left behind, they would point at freed
   // controls and a search hit would focus a dangling reference.
   SetLength(FDisplayOnlyRows, 0);

   // ONE GENERATED PAGE PER TAG THAT HAS NO DESIGNED PANEL.
   //
   // A generated page is a child of layContent carrying a section Tag, so it is
   // found by exactly the same tvNavChange loop as a designed one. That also
   // means a tag may have ONE panel: generating a page for a tag that already
   // has a designed panel would put two panels on screen at once, and binding a
   // second control to a key that already has one makes both write, with the
   // operator seeing whichever loaded last.
   //
   // NAV_CONTEST and NAV_ADVANCED are panel-less pages built by key prefix,
   // with the settings TPrefsPlacements puts on them after the prefix rows.
   MakeDesignedPagesScroll;

   total := 0;
   total := total + BuildGeneratedSection(NAV_CONTEST, 'Contest settings',
                                          ['contest.']);
   total := total + BuildGeneratedSection(NAV_ADVANCED, 'Advanced',
                                          ['advanced.']);

   (* THE PLACED PAGES AND BLOCKS (issue 235).  A leaf with no designed panel
     is a whole generated page; a designed page that has room takes a block
     anchored under its last designed control.  Every page tag the placement
     table names must have its builder here -- uTestPrefsPlacement lists them. *)
   total := total + BuildPlacedSection(NAV_MESSAGES, SPrefsNavMessages);
   total := total + BuildPlacedSection(NAV_ENTRY, SPrefsNavEntryAndDupeChecking);
   total := total + BuildPlacedSection(NAV_CWCHARACTERS,
                                       SPrefsNavCWSpeedAndCharacters);
   total := total + BuildPlacedSection(NAV_PRINTEDLOG,
                                       SPrefsNavPrintedLog + LineEnding +
                                       SPrefsPrintedLogNote);
   total := total + BuildPlacedSection(NAV_CONTESTQTC, SPrefsNavQTC);
   total := total + BuildPlacedSection(NAV_CONTESTQSO, SPrefsNavQSOSettings);
   total := total + BuildPlacedSection(NAV_CONTESTQUICKQSL, SPrefsNavQuickQSL);
   total := total + BuildPlacedSection(NAV_CONTESTMODES, SPrefsGroupModes);
   total := total + BuildPlacedSection(NAV_CONTESTINITIALEX, SPrefsGroupInitialExchange);
   total := total + BuildPlacedSection(NAV_CONTESTMULTS, SPrefsGroupMultiplierData);
   (* The contest's CATEGORY settings, then the station's header defaults,
     which are not setting rows. *)
   box := NewGeneratedPage(NAV_CONTESTCABRILLO, SPrefsNavCabrilloHeadings);
   boxY := GENERATED_PAGE_FIRST_ROW;
   total := total + AddPlacedRows(box, NAV_CONTESTCABRILLO, boxY);
   AddCabrilloDefaultRows(box, boxY);
   total := total + BuildPlacedSection(NAV_CONTESTRULES, SPrefsNavContestRules);
   total := total + BuildPlacedSection(NAV_LOGDISPLAY, SPrefsNavLogDisplay);
   total := total + BuildPlacedSection(NAV_FILES, SPrefsNavFilesAndUpdates);
   total := total + BuildPlacedSection(NAV_BANDMAPWINDOW, SPrefsNavBandMapWindow);
   total := total + BuildPlacedSection(NAV_CLUSTERSPOTS, SPrefsNavClusterSpots);
   (* The special calls page is the list and then its placed row. The list is
     not a setting row, so the page is built here rather than by
     BuildPlacedSection. *)
   box := NewGeneratedPage(NAV_SPECIALCALLS, SSpecialCallsHeading);
   boxY := GENERATED_PAGE_FIRST_ROW;
   AddSpecialCallsEditor(box, boxY);
   total := total + AddPlacedRows(box, NAV_SPECIALCALLS, boxY);

   total := total + BuildPlacedBlock(layBandMap,  chkSwapPacketSpotRadios, NAV_BANDMAP,  host);
   total := total + BuildPlacedBlock(laySO2RBox,  grpHeadphones,           NAV_SO2RBOX,  host);
   total := total + BuildPlacedBlock(layStation,  edtMainCallsign,         NAV_STATION,  host);
   total := total + BuildPlacedBlock(laySCP,      chkNameFlag,             NAV_SCP,      host);
   total := total + BuildPlacedBlock(layNetwork,  lblNetHint,              NAV_NETWORK,  host);
   total := total + BuildPlacedBlock(layAudio,    cardDVK,                 NAV_AUDIO,    host);
   total := total + BuildPlacedBlock(layTwoRadio, lblTwoRadioHint,         NAV_TWORADIO, host);
   total := total + BuildPlacedBlock(layWSJTX,    lblWSJTXTCIHint,         NAV_WSJTX,    host);
   total := total + BuildPlacedBlock(layUDP,      lblUDPHint,              NAV_UDPBROADCAST, host);
   total := total + BuildPlacedBlock(layMMTTY,    lblMMTTYHint,            NAV_MMTTY,    host);
   if MacAppearanceOffered then
      begin
      total := total + BuildPlacedBlock(layAppearance, chkShowContestTimeLeft, NAV_APPEARANCE, host);
      end;
   (* The rebuilt engine row needs its own OnChange (it greys the fldigi rows). *)
   WireDigitalEngineRow;

   (* THE BAND PLAN'S EDIT... BUTTON, under the band and mode rows on the
     Bands page -- the page the proposal gave it.  It is the only route into
     uBandPlanForm from Preferences, and it keeps the editor's own
     whole-section save: the button is not bound to anything. *)
   total := total + BuildPlacedBlock(layBands,    lblBandsHint,            NAV_BANDS,    host);
   AddBandPlanRow(host);

   (* NO GENERATED BLOCK ON APPEARANCE ANY MORE (2026-11-21). It held ROW COUNT
     and WINDOW SIZE under a 'Layout' heading; both are retired since (WINDOW
     SIZE at plan stage e6, after a spell as a designed up/down box), so the
     'appearance.layout.' prefix has no rows and BuildGeneratedBlock had no
     other caller. *)

   total := total + BuildColorsSection;

   CheckEveryInventoriedSettingHasOneEditor;

   // Rebuilt pages start hidden. The selected tree node did not change, so
   // reapply the existing navigation rule to show its replacement page.
   tvNavChange(tvNav);

   logger.Info('[Prefs] generated sections: %d control(s) built', [total]);
end;

(* EXACTLY ONE EDITOR PER SETTING, asked of what was actually built.

  The placement table can only promise one HOME; this counts the editors that
  exist once every page is up -- a binding (designed or generated) or a
  display-only row -- for every setting in the More settings inventory and every
  placed one.  Zero is a setting the operator cannot reach; two is two controls
  writing one value.  Logged at Error, never raised: Preferences still opens. *)
procedure TPrefsForm.CheckEveryInventoriedSettingHasOneEditor;
var
   s: TSettingBase;
   i, k, editors, checked, faults: integer;
begin
   checked := 0;
   faults  := 0;
   FEditorFaults := '';
   for s in AllSettings do
      begin
      if (not IsHoldingPageKey(s.Key)) and
         (PrefsPlacements.PageOf(s.Key) = NAV_NONE) then
         begin
         Continue;
         end;

      editors := 0;
      for i := 0 to FBindings.Count - 1 do
         begin
         if (FBindings.Item(i) <> nil) and
            UnicodeSameText(FBindings.Item(i).Key, s.Key) then
            begin
            Inc(editors);
            end;
         end;
      for k := Low(FDisplayOnlyRows) to High(FDisplayOnlyRows) do
         begin
         if (s.LegacyCommand <> '') and
            UnicodeSameText(FDisplayOnlyRows[k].Command, s.LegacyCommand) then
            begin
            Inc(editors);
            end;
         end;

      Inc(checked);
      if editors <> 1 then
         begin
         Inc(faults);
         FEditorFaults := FEditorFaults + s.Key + ' (' + IntToStr(editors) + ')' + LineEnding;
         logger.Error('[Prefs] "%s" has %d editor(s) in Preferences; it must have exactly one',
                      [s.Key, editors]);
         end;
      end;

   FEditorsChecked := checked;
   logger.Debug('[Prefs] placement check: %d setting(s), %d fault(s)', [checked, faults]);
end;

procedure AddColorsGridColumns(const aGrid: TStringGrid; const aInDark: boolean);
begin
   (* THE Columns COLLECTION DEFINES THE COLUMN COUNT. Never set ColCount beside
     it: the first version set ColCount := 3 AND added three Columns, and the
     grid ended up with the three configured columns plus three empty ones --
     white space to the right of the values -- and a content width that no
     longer matched what was drawn, so it never worked out that it needed to
     scroll (NY4I, 2026-08-22). The collection is what lets one column alone take
     the slack (FillGridFromColumn) and lets a column say it does not edit.

     The pick list still arrives through OnSelectEditor: one editor for the
     whole grid rather than a control per cell. *)
   aGrid.AutoFillColumns := False;   (* a grid that was filled before *)
   aGrid.Columns.Clear;
   aGrid.Columns.Add.Title.Caption := 'Element';
   aGrid.Columns.Add.Title.Caption := 'Text';
   aGrid.Columns.Add.Title.Caption := 'Background';
   aGrid.Columns.Add.Title.Caption := 'Sample';
   (* The element NAME is the row's identity; the sample is an OUTPUT, and
     editing it would offer to change a picture. *)
   aGrid.Columns[COLORS_COL_ELEMENT].ReadOnly := True;
   aGrid.Columns[COLORS_COL_SAMPLE].ReadOnly := True;
   if aInDark then
      begin
      aGrid.Columns.Add.Title.Caption := SColorsInDark;
      aGrid.Columns[COLORS_COL_IN_DARK].ReadOnly := True;
      end;
end;

procedure SizeColorsGridColumns(const aGrid: TStringGrid);
const
   (* Breathing room either side of the text. AutoSize measures the glyphs; this
     is the margin that stops a cell reading as though it were clipped. *)
   COLOR_COL_PADDING = 14;
var
   c, last: integer;
begin
   aGrid.AutoSizeColumns;
   for c := 0 to aGrid.ColCount - 1 do
      begin
      aGrid.ColWidths[c] := aGrid.ColWidths[c] + COLOR_COL_PADDING;
      end;

   (* THEN THE WIDTHS THE OPERATOR DRAGGED LAST TIME, over the measured ones
     (issue 234): measured is the default, dragged is the choice. *)
   last := aGrid.ColCount - 1;
   if last = COLORS_COL_IN_DARK then
      begin
      RestoreGridColumnWidths(aGrid, COLORS_GRID_COLUMNS_NAME, COLORS_COLUMN_TOKENS_IN_DARK);
      end
   else
      begin
      RestoreGridColumnWidths(aGrid, COLORS_GRID_COLUMNS_NAME, COLORS_COLUMN_TOKENS);
      end;

   (* THE LAST COLUMN, A SAMPLE, TAKES THE REST OF THE ROW, so the row ends at the
     grid's right edge at any width (NY4I's bench, issue 234: a white band past
     Sample). Its measured width is its floor, so the sample text is never cut
     off; below that the row clips, because a filled grid shows no horizontal
     bar. *)
   FillGridFromColumn(aGrid, last, aGrid.ColWidths[last]);
end;

procedure KeepColorsGridColumn(const aGrid: TStringGrid; const aCol: integer);
begin
   if aGrid.ColCount > COLORS_COL_IN_DARK then
      begin
      SaveGridColumnWidth(aGrid, COLORS_GRID_COLUMNS_NAME, COLORS_COLUMN_TOKENS_IN_DARK, aCol);
      end
   else
      begin
      SaveGridColumnWidth(aGrid, COLORS_GRID_COLUMNS_NAME, COLORS_COLUMN_TOKENS, aCol);
      end;
end;

(* The same order on every platform. TStringList.Sort asks the system's language
  rules, which on Linux pass over a space: OP MODE came after OPERATOR there. *)
function ByName(aList: TStringList; aFirst, aSecond: integer): integer;
begin
   Result := CompareText(aList[aFirst], aList[aSecond]);
end;

function TPrefsForm.BuildColorsSection: integer;
var
   box: TPanel;
   head: TLabel;
   e: TMainWindowElement;
   g: TFunctionKeyGroup;
   palette: TArray<string>;
   v: string;
   rolesHost: TPanel;
   rolesY, roles: integer;
begin
   // A PANEL, NOT A SCROLL BOX, and the GRID does the scrolling.
   //
   // The other generated pages are scroll boxes because they are a tall column
   // of individual controls.  This one is a single grid that scrolls itself, and
   // nesting it in a scroll box gave neither of them a scrollbar: the box sized
   // itself to the grid, and the grid had been handed absolute bounds while the
   // page was still Visible := False, so it never knew it was too short for
   // fifty rows (NY4I, 2026-08-22: "colors grid has no scroll vertical bars").
   //
   // Aligned rather than positioned, so the layout is right whatever the page
   // is sized to and whenever it is first shown.
   box := TPanel.Create(Self);
   box.Parent      := layContent;
   box.Tag         := NAV_COLORS;
   box.Align       := alClient;
   box.BevelOuter  := bvNone;
   box.Caption     := '';
   box.Color       := clWindow;
   box.ParentColor := False;
   box.Visible     := False;
   TrackGeneratedRoot(box);

   head := TLabel.Create(box);
   head.Parent     := box;
   head.Caption    := 'Colors' + #13#10 +
                      'The colors of each main-window element. ' +
                      'Changes take effect when the window next repaints.';
   head.WordWrap   := True;
   head.Align      := alTop;
   head.Height     := 52;
   head.BorderSpacing.Around := 12;
   head.Font.Style := [fsBold];

   (* THE BAND MAP'S COLOUR ROLES (issue 59): the settings PrefsPlacements puts
     on this page, in a block BELOW the grid. Aligned to the bottom, so the
     grid (alClient) takes what is left and keeps its own scrolling; as tall
     as its rows. The host is a child of this page, so search finds its rows
     here (SectionPanelFor), and it goes with the page on a rebuild. *)
   rolesHost := TPanel.Create(box);
   rolesHost.Parent      := box;
   rolesHost.BevelOuter  := bvNone;
   rolesHost.Caption     := '';
   rolesHost.Color       := clWindow;
   rolesHost.ParentColor := False;
   rolesHost.Align       := alBottom;
   rolesY := 0;
   roles := AddPlacedRows(rolesHost, NAV_COLORS, rolesY);
   rolesHost.Height  := rolesY + 12;
   rolesHost.Visible := roles > 0;

   // FROM THE ENUM, through uRadioConfigApply.PaletteSpellings -- not a list
   // typed in here.  A hand-kept copy would offer a color this build does not
   // have the moment the palette changes, and the applier would then refuse it.
   palette := PaletteSpellings;

   // FREED FIRST: BuildGeneratedSections runs again on every reload (Cancel is
   // the obvious one), and this list is ours rather than a component's child,
   // so it is not freed with the page.  The grid IS a child of the scroll box
   // and goes with it; the pointer is re-assigned below.
   FreeAndNil(FColorElements);
   FColorElements := TStringList.Create;
   FreeAndNil(FColorsInForce);
   FColorsInForce := TStringList.Create;

   FColorGrid := TStringGrid.Create(box);
   FColorGrid.Parent      := box;
   (* The drop-downs under the grid were made first; Tab reads down the page
     (issue 151). *)
   FColorGrid.TabOrder    := 0;
   FColorGrid.Align       := alClient;
   FColorGrid.BorderSpacing.Around := 12;
   (* NO ScrollBars HERE. The columns fill the grid (SizeColorsGridColumns),
     and FillGridFromColumn gives a filled grid a PERMANENT vertical bar and no
     horizontal one: an automatic bar made the fill one bar-width wrong
     whenever the rows and the page height disagreed (FillGridFromColumn says
     why). Fifty rows overflow any page anyway. *)
   FColorGrid.FixedRows   := 1;
   FColorGrid.FixedCols   := 0;
   FColorGrid.Options     := FColorGrid.Options + [goEditing, goVertLine, goHorzLine,
                                                   goColSizing, goSmoothScroll];
   (* No fixed widths: SizeColorColumns measures the real content once the rows
     are loaded. Four numbers guessed here cannot survive a font-size change. *)
   FColorGrid.OnSelectEditor  := ColorGridSelectEditor;
   { The grid paints the sample cell; nothing here creates a control, which is
     the whole reason this page is a grid rather than 150 windows. }
   FColorGrid.OnPrepareCanvas := ColorGridPrepareCanvas;
   FColorGrid.OnSetEditText    := ColorGridSetEditText;
   FColorGrid.OnEditingDone    := ColorGridEditingDone;
   FColorGrid.OnHeaderSized    := ColorGridHeaderSized;
   FPreviewCol := -1;
   FPreviewRow := -1;

   FreeAndNil(FPalette);
   FPalette := TStringList.Create;
   for v in palette do
      begin
      FPalette.Add(v);
      end;

   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      // A nameless element has no window of its own; there is nothing to color
      // and nothing for CheckCommand to have matched either.
      if TWindows[e].mweName = '' then
         begin
         Continue;
         end;
      FColorElements.Add(TWindows[e].mweName);
      end;
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      FColorElements.Add(LclText(FUNCTION_KEY_COLOR_NAMES[g]));
      end;
   (* ONE LIST, IN ORDER (NY4I, 2026-12-23): the function keys stood after WSJTX. *)
   FColorElements.CustomSort(ByName);

   ShowInDarkSample(CanDrawDark);

   Result := FColorElements.Count + roles;
   logger.Debug('[Prefs] colors page: %d element(s) in one grid, %d band map role(s)',
                [FColorElements.Count, roles]);
end;

procedure TPrefsForm.ShowInDarkSample(const aShown: boolean);
begin
   AddColorsGridColumns(FColorGrid, aShown);
   FColorGrid.RowCount := FColorElements.Count + 1;
   (* A NEW GRID HAS NEVER BEEN SIZED, nor have new columns. The flag outlived the
     grid it was set for: the builder runs again on a reload and the old grid went
     with its scroll box, so the new one kept the LCL's default widths. *)
   FColorColumnsSized := False;
   LoadColorRows;
end;

procedure TPrefsForm.ColorGridSelectEditor(Sender: TObject; aCol, aRow: integer;
                                           var Editor: TWinControl);
begin
   (* Only Text and Background reach here: the others are ReadOnly
     columns (AddColorsGridColumns), and the grid asks for no editor there. *)

   // ONE editor, borrowed from the grid and refilled each time it is shown.
   // EditorByStyle is the LCL's own pick-list cell editor; nothing here creates
   // a control, which is the whole reason this page is a grid.
   Editor := TStringGrid(Sender).EditorByStyle(cbsPickList);
   if (Editor is TCustomComboBox) and (FPalette <> nil) then
      begin
      TCustomComboBox(Editor).Items.Assign(FPalette);
      end;
end;

{ The tr4wColors member a spelling names, or -1. The two tables are indexed by
  the same enum, so the name in the grid and the TColor to paint with are the
  same lookup. }
function ColorIndexForName(const aName: string): integer;
var
   c: tr4wColors;
begin
   Result := -1;
   for c := Low(tr4wColors) to High(tr4wColors) do
      begin
      if SameText(tr4wColorsSA[c], Trim(aName)) then
         begin
         Result := Ord(c);
         Exit;
         end;
      end;
end;

function ElementNamed(const aName: string; out aElement: TMainWindowElement): boolean;
var
   e: TMainWindowElement;
begin
   Result := False;
   aElement := Low(TMainWindowElement);
   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      if (TWindows[e].mweName <> '') and UnicodeSameText(TWindows[e].mweName, aName) then
         begin
         aElement := e;
         Result := True;
         Exit;
         end;
      end;
end;

function ColorsRowLook(const aName, aFore, aBack: string; const aDark: boolean;
                       out aDrawnBack, aDrawnFore: Graphics.TColor): boolean;
var
   fg, bg: integer;
   g: TFunctionKeyGroup;
   e: TMainWindowElement;
begin
   aDrawnBack := clWindow;
   aDrawnFore := clWindowText;
   fg := ColorIndexForName(aFore);
   bg := ColorIndexForName(aBack);
   Result := (fg >= 0) and (bg >= 0);
   if not Result then
      begin
      Exit;
      end;

   if FunctionKeyGroupNamed(aName, g) then
      begin
      FunctionKeyPairAs(aDark, g, tr4wColors(bg), tr4wColors(fg), aDrawnBack, aDrawnFore);
      end
   else if ElementNamed(aName, e) then
      begin
      ElementPairAs(aDark, e, tr4wColors(bg), tr4wColors(fg), aDrawnBack, aDrawnFore);
      end
   else
      begin
      Result := False;
      end;

   if aDrawnFore = clDefault then
      begin
      (* No color said: a label takes the window's text color. *)
      aDrawnFore := LightSystemColor(clWindowText);
      end;
end;

{ PAINT THE SAMPLE CELL IN THE COLOURS ITS ROW DESCRIBES.

  OnPrepareCanvas rather than OnDrawCell: the grid still does the drawing, this
  only says what to draw it with, so selection, focus and the rest keep working.
  A row whose spelling matches nothing is left alone -- an unpainted cell is a
  visible "I do not know that colour", which is better than guessing black. }
procedure TPrefsForm.ColorGridPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                            aState: TGridDrawState);
var
   back, fore: Graphics.TColor;
   fgName, bgName: string;
begin
   if (aCol < COLORS_COL_SAMPLE) or (aRow < 1) or (aRow > FColorElements.Count) then
      begin
      Exit;
      end;

   { The cell still holds the OLD spelling while the drop-down is open, so the
     value being chosen wins for the row it belongs to. That is what makes this
     a demonstration rather than a report: NY4I, 2026-08-28, "the change needs
     to be immediate. This is a way the user can demo the colors." }
   fgName := FColorGrid.Cells[COLORS_COL_FG, aRow];
   bgName := FColorGrid.Cells[COLORS_COL_BG, aRow];
   if aRow = FPreviewRow then
      begin
      if FPreviewCol = COLORS_COL_FG then
         begin
         fgName := FPreviewText;
         end
      else if FPreviewCol = COLORS_COL_BG then
         begin
         bgName := FPreviewText;
         end;
      end;

   if not ColorsRowLook(FColorElements[aRow - 1], fgName, bgName,
                        aCol = COLORS_COL_IN_DARK, back, fore) then
      begin
      Exit;
      end;

   FColorGrid.Canvas.Brush.Color := back;
   FColorGrid.Canvas.Font.Color  := fore;
end;

(* In capitals, as every other name in the list (NY4I, 2026-12-23). *)
function FunctionKeyRowCaption(const aGroup: TFunctionKeyGroup): string;
begin
   Result := RC_FKEYS;
   if aGroup = fkgMiddle then
      begin
      Result := SColorsFunctionKeysMiddle;
      end;
   Result := UnicodeUpperCase(Result);
end;

procedure TPrefsForm.LoadColorRows;
var
   i, c: integer;
   e: TMainWindowElement;
   g: TFunctionKeyGroup;
begin
   if (FColorGrid = nil) or (FColorElements = nil) then
      begin
      Exit;
      end;

   // FROM THE LIVE VALUES, not from the store.  The store may hold nothing yet
   // on a station that has never saved, and TWindows is what is actually on
   // screen -- which is what the operator is editing.
   FColorGrid.BeginUpdate;
   try
      for i := 0 to FColorElements.Count - 1 do
         begin
         if FunctionKeyGroupNamed(FColorElements[i], g) then
            begin
            FColorGrid.Cells[COLORS_COL_ELEMENT, i + 1] := LclText(FunctionKeyRowCaption(g));
            FColorGrid.Cells[COLORS_COL_FG, i + 1] := LclText(tr4wColorsSA[FunctionKeyColors[g].Fore]);
            FColorGrid.Cells[COLORS_COL_BG, i + 1] := LclText(tr4wColorsSA[FunctionKeyColors[g].Back]);
            end
         else
            begin
            FColorGrid.Cells[COLORS_COL_ELEMENT, i + 1] := FColorElements[i];
            if ElementNamed(FColorElements[i], e) then
               begin
               FColorGrid.Cells[COLORS_COL_FG, i + 1] := LclText(tr4wColorsSA[TWindows[e].mweColor]);
               FColorGrid.Cells[COLORS_COL_BG, i + 1] := LclText(tr4wColorsSA[TWindows[e].mweBackG]);
               end;
            end;
         { SOMETHING TO READ, not a swatch. The question the sample has to
           answer is "can I read this during a contest", so it carries
           letters and digits at the size the grid draws -- a plain block
           of colour would not answer it. }
         for c := COLORS_COL_SAMPLE to FColorGrid.ColCount - 1 do
            begin
            FColorGrid.Cells[c, i + 1] := 'W1AW 599 14.025';
            end;
         end;
   finally
      FColorGrid.EndUpdate;
   end;
   NoteColorsInForce;

   SizeColorColumns;
end;

{ FIT THE COLUMNS TO WHAT IS IN THEM, ONCE.

  The widths were four fixed numbers -- 260/170/170/170 -- chosen before the
  Sample column existed. They were too wide for the three text columns and too
  narrow overall, so the page opened needing a horizontal scroll and the sample
  itself was cut off mid-word (NY4I's screenshot, 2026-08-28: "W1A|").

  AutoSizeColumns is the LCL's own measurement -- it asks the canvas about the
  real strings in the real font, which is the only thing that can answer this
  when the operator's font size is a setting.

  ONCE, AND ONLY ONCE, which is the other half of what was asked: "If the user
  resizes the columns or forms, we want to capture that but the default should
  be readable without scrolling." LoadColorRows runs again on Cancel-and-reload,
  and re-sizing there would silently undo a width the operator had dragged. }
{ EVERY KEYSTROKE AND EVERY PICK, while the editor is still open.

  The grid does not write the cell until editing finishes, so without this the
  sample only caught up after the operator moved away -- too late to be a
  preview. The chosen value is remembered and the row redrawn; nothing is
  written to the grid here, because the grid owns the cell and writing it
  underneath its own editor is how editors get confused. }
function TPrefsForm.ColorRowText(const aRow: integer): string;
begin
   Result := UpperCase(Trim(string(FColorGrid.Cells[COLORS_COL_FG, aRow])) + '|' +
                       Trim(string(FColorGrid.Cells[COLORS_COL_BG, aRow])));
end;

procedure TPrefsForm.NoteColorsInForce;
var
   row: integer;
begin
   FColorsInForce.Clear;
   for row := 1 to FColorGrid.RowCount - 1 do
      begin
      FColorsInForce.Add(LclText(ColorRowText(row)));
      end;
end;

procedure TPrefsForm.ColorGridSetEditText(Sender: TObject; aCol, aRow: integer;
                                          const aValue: AnsiString);
begin
   FPreviewCol  := aCol;
   FPreviewRow  := aRow;
   FPreviewText := string(aValue);
   FColorGrid.InvalidateRow(aRow);
   (* A GRID HAS NO OnChange, so HookDirtyMarker passes it by, and Save stayed
     gray (issue 537). The grid has put the text in the cell already. Opening a
     cell, or choosing the color it has, changes nothing. *)
   if (aRow >= 1) and (aRow <= FColorsInForce.Count) and
      (ColorRowText(aRow) <> string(FColorsInForce[aRow - 1])) then
      begin
      MarkDirty(Sender);
      end;
end;

{ The cell holds the value now, so the override has to go -- otherwise a stale
  preview would outlive the edit and paint the next row it happened to match. }
procedure TPrefsForm.ColorGridEditingDone(Sender: TObject);
begin
   FPreviewCol := -1;
   FPreviewRow := -1;
   FPreviewText := '';
   if FColorGrid <> nil then
      begin
      FColorGrid.Invalidate;
      end;
end;

procedure TPrefsForm.SizeColorColumns;
begin
   if FColorColumnsSized or (FColorGrid = nil) then
      begin
      Exit;
      end;

   SizeColorsGridColumns(FColorGrid);

   FColorColumnsSized := True;
end;

(* A COLOURS COLUMN WAS DRAGGED: marked for the settings file, written when
  this window closes, at exit or by the layout autosave (issue 234). The last
  column has no token, so a drag of the fill column marks nothing. There is no
  zero-width column after it for the LCL to widen instead (the External logger grid's
  StartColSizing case), so no guard is needed here. *)
procedure TPrefsForm.ColorGridHeaderSized(Sender: TObject; IsColumn: boolean;
                                          Index: integer);
begin
   if not IsColumn then
      begin
      Exit;
      end;

   KeepColorsGridColumn(FColorGrid, Index);
end;

procedure TPrefsForm.SaveColorRows;
var
   i: integer;
begin
   if (FStore = nil) or (FColorGrid = nil) or (FColorElements = nil) then
      begin
      Exit;
      end;

   for i := 0 to FColorElements.Count - 1 do
      begin
      FStore.SetElementColors(FColorElements[i],
                              Trim(FColorGrid.Cells[1, i + 1]),
                              Trim(FColorGrid.Cells[2, i + 1]));
      end;

   // Straight onto the program as well as into the store, so the change is
   // visible without a restart -- the same reason ApplyLoggingSettings is
   // called from here.
   ApplyElementColors(FStore);
   NoteColorsInForce;
end;

// Build one generated page and return how many controls it carries.
//
// Returns 0 rather than failing when a prefix matches nothing -- a page with no
// settings is a real state while the tail is being re-homed -- but the count is
// logged, so an unexpected zero is visible instead of silent.
function TPrefsForm.BuildGeneratedSection(const aTag: NativeInt; const aHeading: string;
                                          const aPrefixes: array of string): integer;
var
   box: TScrollBox;
   p: string;
   y, n: integer;
begin
   box := NewGeneratedPage(aTag, aHeading);

   y := GENERATED_PAGE_FIRST_ROW;
   n := 0;
   for p in aPrefixes do
      begin
      n := n + AddGeneratedRows(box, p, y);
      end;

   (* Then whatever TPrefsPlacements puts on this page (issue 235).  Nothing
     names NAV_CONTEST today -- its placed rows went to the Contest leaves --
     but a placement there would still be built. *)
   n := n + AddPlacedRows(box, aTag, y);

   Result := n;
   logger.Debug('[Prefs] generated page tag=%d -> %d setting(s)', [aTag, n]);
end;

(* THE SCROLL BOX OF A DESIGNED PAGE, or the page itself when it has none.

  A designed page is a fixed-height TPanel, which cannot scroll, while a
  generated page is a TScrollBox. So Band Map -- designed controls plus a placed
  block -- ran past its panel with nothing to scroll to, and the last row was
  clipped away (NY4I, macOS 2026-11-23: "other leafs scroll though"). *)
function PageScrollName(const aPage: TWinControl): string;
begin
   Result := string(aPage.Name) + '_scroll';
end;

function PlacedBlockName(const aParent: TWinControl): string;
begin
   Result := 'gen_block_' + string(aParent.Name);
end;

function TPrefsForm.PageHost(const aPage: TWinControl): TWinControl;
var
   i: integer;
begin
   Result := aPage;
   for i := 0 to aPage.ControlCount - 1 do
      begin
      if (aPage.Controls[i] is TScrollBox) and
         (string(aPage.Controls[i].Name) = PageScrollName(aPage)) then
         begin
         Result := TWinControl(aPage.Controls[i]);
         Exit;
         end;
      end;
end;

(* EVERY DESIGNED PAGE SCROLLS. Each tagged TPanel child of layContent gets one
  alClient TScrollBox and its designed controls move into it, so a page taller
  than the window shows a vertical scrollbar exactly when it needs one. Code only:
  the .lfm is untouched.

  IDEMPOTENT -- BuildGeneratedSections runs again on every reload (Cancel), and a
  page that already has its box is left alone.

  THE TAB ORDER IS KEPT: a control moved to a new parent is appended to that
  parent's tab list in the order it was moved, so the designed TabOrder is
  recorded first and written back after.

  AN ANCHOR TO THE PAGE IS RE-POINTED AT THE BOX. The LCL ignores an anchor
  whose control is neither the parent nor a sibling (TAnchorSide.
  CheckSidePosition), so a designed control anchored to its page's edge would
  silently lose that anchor once it lives in the box. The Network page's hints
  anchor to the page's right edge (2026-11-26); the controls otherwise move
  together and keep their anchors to each other. The horizontal bar is
  switched off: the pages are laid out to the panel's width and a sideways
  scroll would only be a defect. *)
procedure TPrefsForm.MakeDesignedPagesScroll;
var
   i, j, n, k: integer;
   page: TWinControl;
   box: TScrollBox;
   moving: array of TControl;
   wins: array of TWinControl;
   keys: array of integer;
   swapW: TWinControl;
   swapK: integer;
   side: TAnchorKind;
begin
   for i := 0 to layContent.ControlCount - 1 do
      begin
      if not (layContent.Controls[i] is TPanel) then
         begin
         Continue;
         end;
      page := TWinControl(layContent.Controls[i]);
      if (page.Tag = NAV_NONE) or (PageHost(page) <> page) then
         begin
         Continue;
         end;

      n := page.ControlCount;
      SetLength(moving, n);
      SetLength(wins, 0);
      SetLength(keys, 0);
      for j := 0 to n - 1 do
         begin
         moving[j] := page.Controls[j];
         if moving[j] is TWinControl then
            begin
            k := Length(wins);
            SetLength(wins, k + 1);
            SetLength(keys, k + 1);
            wins[k] := TWinControl(moving[j]);
            keys[k] := wins[k].TabOrder;
            end;
         end;

      box := TScrollBox.Create(Self);
      box.Name        := AnsiString(PageScrollName(page));
      box.Parent      := page;
      (* The page's size BEFORE the controls move in. The page is not laid out
        yet, so alClient alone leaves the class default (150 wide), and a control
        anchored left and right grew by the difference (issue 527). *)
      box.SetBounds(0, 0, page.ClientWidth, page.ClientHeight);
      box.Align       := alClient;
      box.BorderStyle := bsNone;
      box.Color       := clWindow;
      box.ParentColor := False;
      box.HorzScrollBar.Visible := False;
      box.AutoScroll  := True;
      box.OnMouseDown := SearchPageMouseDown;   // a click on the page closes the search list

      for j := 0 to n - 1 do
         begin
         moving[j].Parent := box;
         for side := Low(TAnchorKind) to High(TAnchorKind) do
            begin
            if moving[j].AnchorSide[side].Control = page then
               begin
               moving[j].AnchorSide[side].Control := box;
               end;
            end;
         end;

      (* Sort by the recorded tab position (a short insertion sort -- a page
        holds a few dozen controls), then number them in that order. *)
      for j := 1 to High(wins) do
         begin
         k := j;
         while (k > 0) and (keys[k - 1] > keys[k]) do
            begin
            swapW := wins[k];
            wins[k] := wins[k - 1];
            wins[k - 1] := swapW;
            swapK := keys[k];
            keys[k] := keys[k - 1];
            keys[k - 1] := swapK;
            Dec(k);
            end;
         end;
      for j := 0 to High(wins) do
         begin
         wins[j].TabOrder := j;
         end;
      end;
end;

(* A whole generated page holding the settings TPrefsPlacements puts on aTag,
  in table order.  Issue 235's leaves are built this way. *)
function TPrefsForm.BuildPlacedSection(const aTag: NativeInt;
                                       const aHeading: string): integer;
var
   box: TScrollBox;
   y: integer;
begin
   box := NewGeneratedPage(aTag, aHeading);
   y := GENERATED_PAGE_FIRST_ROW;
   Result := AddPlacedRows(box, aTag, y);
   logger.Debug('[Prefs] placed page tag=%d -> %d setting(s)', [aTag, Result]);
end;

(* The empty scrolling page a generated section is built in: a child of
  layContent carrying the section Tag, so tvNav finds it exactly as it finds a
  designed panel, with a bold heading at the top. *)
function TPrefsForm.NewGeneratedPage(const aTag: NativeInt;
                                     const aHeading: string): TScrollBox;
var
   box: TScrollBox;
   head: TLabel;
begin
   box := TScrollBox.Create(Self);
   box.Parent      := layContent;
   box.Tag         := aTag;          // tvNavChange finds it by this and nothing else
   box.Align       := alClient;
   box.BorderStyle := bsNone;
   box.Color       := clWindow;
   box.ParentColor := False;
   box.Visible     := False;         // tvNavChange owns visibility
   box.OnMouseDown := SearchPageMouseDown;   // a click on the page closes the search list
   TrackGeneratedRoot(box);

   head := TLabel.Create(box);
   head.Parent    := box;
   head.Caption   := aHeading;
   head.WordWrap  := True;
   head.SetBounds(16, 12, 620, 40);
   head.Font.Style := [fsBold];

   Result := box;
end;

(* A block on a DESIGNED panel holding the settings TPrefsPlacements puts on
  aPageTag, in table order (issue 235).

  ANCHORED UNDER aBelow, the panel's last designed control, rather than at a
  literal top: the designed controls are scaled with the form and these rows are
  not, so a literal that cleared them at 96 dpi would overlap them at 150%.  The
  host is as tall as its rows -- the page below it is the designer's, not ours.
  Its headings are the placements' groups.  aHost comes back so a caller can
  add a row that is not a setting (AddBandPlanRow). *)
function TPrefsForm.BuildPlacedBlock(const aParent: TWinControl; const aBelow: TControl;
                                     const aPageTag: NativeInt;
                                     out aHost: TPanel): integer;
var
   y: integer;
begin
   (* The block goes on the page's scroll box, beside aBelow, which
     MakeDesignedPagesScroll moved there with the rest of the designed
     controls. *)
   aHost  := NewGeneratedBlock(PageHost(aParent), aBelow, '', y);
   Result := AddPlacedRows(aHost, aPageTag, y);
   aHost.Height  := y;
   aHost.Visible := Result > 0;
   logger.Debug('[Prefs] placed block on %s (page %d) -> %d setting(s)',
                [aParent.Name, aPageTag, Result]);
end;

(* The host panel and heading of a block on a designed page; aHeading '' for no
  heading.  aY comes back as the top of the first row.  With aBelow the host is anchored under it at the
  panel's full width; without it the caller positions the host.

  A HOST PANEL rather than parenting straight onto the designed page, so the
  block is one thing to free when BuildBindings runs again. Parenting the rows
  directly would leave them scattered among the designer's controls with nothing
  to free them by. *)
function TPrefsForm.NewGeneratedBlock(const aParent: TWinControl; const aBelow: TControl;
                                      const aHeading: string; out aY: integer): TPanel;
var
   head: TLabel;
begin
   Result := TPanel.Create(Self);
   Result.Parent      := aParent;
   (* NAMED BEFORE THE CAPTION IS CLEARED (TControl.SetName copies the name
     onto a caption that still equals the old one), and named at all so
     uTestPrefsLayout can find the block. One block per parent, and the
     previous build's roots are freed before this one starts. *)
   Result.Name        := AnsiString(PlacedBlockName(aParent));
   Result.BevelOuter  := bvNone;
   Result.Color       := clWindow;
   Result.ParentColor := False;
   Result.Caption     := '';
   TrackGeneratedRoot(Result);

   (* AS WIDE AS ITS PARENT BY ANCHORS, NEVER BY A COPIED ClientWidth
     (2026-11-26, every BuildPlacedBlock page on all three platforms). The
     parent is a page's scroll box (MakeDesignedPagesScroll), created alClient
     inside a page that has not been shown, so at this moment it still has the
     class default width of 150 px: a Width copied from it once clipped every
     row control at GENERATED_CTRL_X (330) out of sight. Both sides hang from
     the parent's edges instead, so the host follows the box whenever the
     LCL lays it out; the top still hangs from aBelow. *)
   if aBelow <> nil then
      begin
      Result.AnchorSideLeft.Control  := aParent;
      Result.AnchorSideLeft.Side     := asrLeft;
      Result.AnchorSideRight.Control := aParent;
      Result.AnchorSideRight.Side    := asrRight;
      Result.AnchorSideTop.Control   := aBelow;
      Result.AnchorSideTop.Side      := asrBottom;
      Result.BorderSpacing.Top       := 12;
      Result.BorderSpacing.Bottom    := 12;   // room under the last row when it scrolls into view
      Result.Anchors := [akLeft, akTop, akRight];
      end;

   aY := 0;
   if aHeading <> '' then
      begin
      head := TLabel.Create(Result);
      head.Parent     := Result;
      head.Caption    := aHeading;
      head.SetBounds(16, aY, 500, 18);
      head.Font.Style := [fsBold];
      Inc(aY, 26);
      end;
end;

// Remember a generated container so the next BuildBindings can free it.
procedure TPrefsForm.TrackGeneratedRoot(const aControl: TControl);
var
   n: integer;
begin
   n := Length(FGeneratedRoots);
   SetLength(FGeneratedRoots, n + 1);
   FGeneratedRoots[n] := aControl;
end;

// Emit a label and a control for every registered setting whose key starts with
// aKeyPrefix, advancing aY. Returns how many rows it added.
//
// CONTROL CHOICE, in this order and for these reasons:
//   * ctBoolean            -> CHECK BOX. AllowedValues cannot answer this (it
//                             speaks only for ckArray), so a boolean would
//                             otherwise render as a text field that happily
//                             accepts "maybe".
//   * AllowedValues <> []  -> DROP-DOWN, filled BY THE BINDING from the setting
//                             itself. A ckArray is a discrete allow-list, so a
//                             text box offers values the program will refuse
//                             (NY4I, 2026-08-16).
//   * otherwise            -> text box.
//
// A read-only row (crJ 2 or 3) renders DISABLED rather than hidden: Ctrl-J
// showed those values and operators read them, so hiding them loses
// information -- but letting them be edited would invite changing something the
// next contest selection silently overwrites.
// The way back into the band plan editor.  See AddGeneratedRows for why the two
// ctFreqList rows carry a button rather than a text box.
//
// PARENT 0, NOT Self.Handle, and that is the documented contract rather than an
// omission: ShowModalOverWin32Parent disables a WIN32 parent because LCL modal
// forms disable only LCL ones.  Preferences IS an LCL form, so ShowModal
// already covers it, and passing a handle here would disable and re-enable it a
// second time from underneath the LCL's own bookkeeping.  uOption still passes
// its handle because it is still a raw Win32 window.
procedure TPrefsForm.GeneratedBandPlanClick(Sender: TObject);
begin
   ShowBandPlan;
end;

(* Every registered setting whose key starts with aKeyPrefix, EXCEPT one that
  TPrefsPlacements puts on another page -- its row is built there, and two rows
  would be two editors for one value. *)
function TPrefsForm.AddGeneratedRows(const aParent: TWinControl; const aKeyPrefix: string;
                                     var aY: integer): integer;
var
   s: TSettingBase;
   rows: array of TSettingBase;
begin
   rows := nil;
   for s in AllSettings do
      begin
      if not UnicodeSameText(Copy(s.Key, 1, Length(aKeyPrefix)), aKeyPrefix) then
         begin
         Continue;
         end;
      if PrefsPlacements.PageOf(s.Key) <> NAV_NONE then
         begin
         Continue;
         end;
      SetLength(rows, Length(rows) + 1);
      rows[High(rows)] := s;
      end;

   Result := AddSettingRows(aParent, rows, aY);
end;

(* THE SPECIAL CALLS EDITOR, at the top of DX Cluster > Special calls (2026-12-20).

  CALL AND NOTE BOXES OVER A LIST THAT IS NEVER TYPED IN. The first version was
  edited in the grid's own cells, and the list sorts itself as it is stored, so
  the open cell ended up over another station's row: it overwrote that station,
  and raised EGridException when the row it stood on had gone (GUI test,
  2026-12-20). A list that is only read cannot do either.

  Enter or Add keeps what is in the boxes; a call already listed takes the new
  note. Choosing a row puts it in the boxes, to change its note or remove it.
  It takes effect and is saved at once, like a right-click on a spot; it is not
  part of the Apply/Cancel store, which holds only settings rows. An entry that
  is not one stays in the boxes and the line under them says why. *)
procedure TPrefsForm.AddSpecialCallsEditor(const aParent: TWinControl; var aY: integer);
const
   GRID_W   = 600;
   GRID_H   = 170;
   CALL_W   = 140;
   BUTTON_W = 90;
   GAP      = 8;
var
   caption: TLabel;
   btn: TButton;

   function NewLabel(const aText: string; aLeft, aTop, aWidth: integer): TLabel;
   begin
      Result := TLabel.Create(aParent);
      Result.Parent   := aParent;
      Result.AutoSize := False;
      Result.WordWrap := True;
      Result.Caption  := LclText(aText);
      Result.SetBounds(aLeft, aTop, aWidth,
                       WrappedTextHeight(Result.Font, Result.Caption, aWidth));
   end;

   function NewBox(const aName: TComponentName; aLabel: TLabel; aWidth: integer): TEdit;
   begin
      Result := TEdit.Create(aParent);
      Result.Parent    := aParent;
      Result.Name      := aName;
      Result.Text      := '';
      Result.SetBounds(aLabel.Left, aY, aWidth, Result.Height);
      Result.OnKeyDown := SpecialCallKeyDown;
      (* Its own handler, so HookDirtyMarkers leaves it alone: an added call is
        already saved, and must not make Cancel ask about unsaved changes. *)
      Result.OnChange  := SpecialCallBoxChanged;
      aLabel.FocusControl := Result;
   end;

begin
   (* The heading is the page's own title. *)
   caption := NewLabel(SSpecialCallsNote, 16, aY, GRID_W);
   Inc(aY, caption.Height + 8);

   (* The captions of both boxes on one line, then the boxes, then Add. *)
   caption := NewLabel(SSpecialCallsColCall, 16, aY, CALL_W);
   Inc(aY, caption.Height + 2);
   FSpecialCallBox := NewBox('edtSpecialCall', caption, CALL_W);
   FSpecialCallBox.CharCase := ecUppercase;
   caption := NewLabel(SSpecialCallsColNote, 16 + CALL_W + GAP,
                       caption.Top, GRID_W - CALL_W - BUTTON_W - 2 * GAP);
   FSpecialNoteBox := NewBox('edtSpecialNote', caption, caption.Width);

   btn := TButton.Create(aParent);
   btn.Parent  := aParent;
   btn.Caption := LclText(SSpecialCallsAdd);
   btn.OnClick := SpecialCallAddClick;
   btn.SetBounds(16 + GRID_W - BUTTON_W, aY - 1, BUTTON_W, FSpecialCallBox.Height + 2);
   Inc(aY, FSpecialCallBox.Height + 4);

   (* THE ANSWER IS BESIDE THE QUESTION: under the boxes, not under the list,
     where it was below the visible part of the page. Room for two lines. *)
   FSpecialMessage := NewLabel('X', 16, aY, GRID_W);
   FSpecialMessage.Height  := 2 * FSpecialMessage.Height;
   FSpecialMessage.Caption := '';
   Inc(aY, FSpecialMessage.Height + 4);

   FSpecialGrid := TStringGrid.Create(aParent);
   FSpecialGrid.Parent     := aParent;
   FSpecialGrid.Name       := 'gen_specialCalls';
   FSpecialGrid.SetBounds(16, aY, GRID_W, GRID_H);
   FSpecialGrid.FixedRows  := 1;
   FSpecialGrid.FixedCols  := 0;
   FSpecialGrid.ColCount   := 2;
   FSpecialGrid.RowCount   := 1;
   FSpecialGrid.Options    := FSpecialGrid.Options - [goEditing, goRangeSelect] +
                              [goRowSelect, goVertLine, goHorzLine, goSmoothScroll];
   FSpecialGrid.Cells[0, 0] := LclText(SSpecialCallsColCall);
   FSpecialGrid.Cells[1, 0] := LclText(SSpecialCallsColNote);
   FSpecialGrid.ColWidths[0] := CALL_W;
   FSpecialGrid.ColWidths[1] := GRID_W - CALL_W - 24;
   (* Both: a click on the row already chosen moves nothing, and an arrow key
     is not a click. *)
   FSpecialGrid.OnClick     := SpecialCallRowChosen;
   FSpecialGrid.OnSelection := SpecialCallRowSelected;
   Inc(aY, GRID_H + 6);

   btn := TButton.Create(aParent);
   btn.Parent  := aParent;
   btn.Caption := LclText(SSpecialCallsRemove);
   btn.OnClick := SpecialCallRemoveClick;
   btn.SetBounds(16, aY, BUTTON_W, 24);
   Inc(aY, 36);

   FillSpecialCallBoxes('', '');
   LoadSpecialCallRows;
end;

(* THE STATION DEFAULTS OF THE CABRILLO HEADER (issue 327). Preferences is where
  they are edited; the summary window edits the contest's copy. Read from and
  written to the configuration store's header section, the one definition of
  them. The labels are the Cabrillo tag names, as in the summary window, and are
  not translated. *)
procedure TPrefsForm.AddCabrilloDefaultRows(const aParent: TWinControl; var aY: integer);
var
   tag: CabrilloTags;
   note, lbl: TLabel;
   combo: TComboBox;
   edit: TEdit;
   box: TWinControl;
   values: TArray<string>;
   stored: string;
   i, n: integer;
begin
   Inc(aY, 8);
   note := TLabel.Create(aParent);
   note.Parent   := aParent;
   note.AutoSize := False;
   note.WordWrap := True;
   note.Caption  := LclText(SPrefsCabrilloStationDefaults);
   note.SetBounds(16, aY, 600,
                  WrappedTextHeight(note.Font, note.Caption, 600));
   Inc(aY, note.Height + 8);

   for tag := Low(CabrilloTags) to High(CabrilloTags) do
      begin
      if not CabrilloTagsArray[tag].ctrSave then
         begin
         Continue;
         end;
      stored := FStore.Header(CABRILLOSECTION).Values[LclText(CabrilloTagsArray[tag].ctrTag)];

      lbl := TLabel.Create(aParent);
      lbl.Parent  := aParent;
      lbl.Caption := LclText(Copy(CabrilloTagsArray[tag].ctrTag, 2, MaxInt));
      lbl.SetBounds(16, aY + 4, GENERATED_LABEL_W, 18);

      n := Length(FCabrilloBoxes);
      (* EACH BOX IS NAMED BEFORE IT IS FILLED: naming a control puts the name in
        a text that is still equal to the old one, both blank here. *)
      if CabrilloTagsArray[tag].ctrList then
         begin
         combo := TComboBox.Create(aParent);
         combo.Name := AnsiString('gen_cabrillo' + IntToStr(Ord(tag)));
         combo.Parent := aParent;
         if CabrilloTagsArray[tag].ctrOpen then
            begin
            combo.Style := csDropDown;
            end
         else
            begin
            combo.Style := csDropDownList;
            end;
         values := CategoryValuesFor(tag);
         for i := 0 to High(values) do
            begin
            combo.Items.Add(LclText(values[i]));
            end;
         combo.ItemIndex := combo.Items.IndexOf(LclText(stored));
         if combo.ItemIndex < 0 then
            begin
            combo.Text := LclText(stored);
            end;
         combo.OnChange := MarkDirty;
         box := combo;
         SetLength(FCabrilloLoaded, n + 1);
         FCabrilloLoaded[n] := string(combo.Text);
         end
      else
         begin
         edit := TEdit.Create(aParent);
         edit.Name   := AnsiString('gen_cabrillo' + IntToStr(Ord(tag)));
         edit.Parent := aParent;
         edit.Text   := LclText(stored);
         edit.OnChange := MarkDirty;
         box := edit;
         SetLength(FCabrilloLoaded, n + 1);
         FCabrilloLoaded[n] := string(edit.Text);
         end;
      box.SetBounds(GENERATED_CTRL_X, aY, GENERATED_CTRL_W, box.Height);
      lbl.FocusControl := box;
      ApplyAccessibleName(box, lbl.Caption);

      SetLength(FCabrilloBoxes, n + 1);
      SetLength(FCabrilloTags, n + 1);
      FCabrilloBoxes[n] := box;
      FCabrilloTags[n]  := CabrilloTagsArray[tag].ctrTag;
      Inc(aY, GENERATED_ROW_H);
      end;
end;

(* Only a box the operator changed is written into the store, which SaveStore
  then writes to the file. *)
procedure TPrefsForm.SaveCabrilloDefaults;
var
   i: integer;
   text: string;
begin
   for i := 0 to High(FCabrilloBoxes) do
      begin
      if FCabrilloBoxes[i] is TComboBox then
         begin
         text := string(TComboBox(FCabrilloBoxes[i]).Text);
         end
      else
         begin
         text := string(TEdit(FCabrilloBoxes[i]).Text);
         end;
      if text <> FCabrilloLoaded[i] then
         begin
         FStore.Header(CABRILLOSECTION).Values[LclText(FCabrilloTags[i])] := LclText(text);
         FCabrilloLoaded[i] := text;
         end;
      end;
end;

(* THE ONE WAY THE PROGRAM WRITES THE BOXES. What it wrote is remembered, so an
  entry only looked at is never taken for one the operator typed: a station
  removed by a right-click came back at the next save (GUI test, 2026-12-20). *)
procedure TPrefsForm.FillSpecialCallBoxes(const aCall, aNote: string);
begin
   if FSpecialCallBox = nil then
      begin
      Exit;
      end;
   FSpecialCallChosen := aCall;
   FSpecialNoteChosen := aNote;
   FSpecialCallBox.Text := LclText(aCall);
   FSpecialNoteBox.Text := LclText(aNote);
end;

(* Apply is offered while an entry is typed and not added, since it adds it. *)
procedure TPrefsForm.SpecialCallBoxChanged(Sender: TObject);
begin
   ShowUnsavedWork;
end;

(* THE BOXES HOLD WHAT THE PROGRAM PUT THERE: a chosen row, or nothing. *)
function TPrefsForm.SpecialCallBoxesAreUntouched: boolean;
begin
   Result := (Trim(UTF8Decode(FSpecialCallBox.Text)) = FSpecialCallChosen) and
             (Trim(UTF8Decode(FSpecialNoteBox.Text)) = FSpecialNoteChosen);
end;

(* THE LIST CHANGED, here or by a right-click on a spot. Boxes that only show a
  row whose call has just been removed are emptied; what the operator typed is
  his and stays. Safe to run inside this page's own Add and Remove, which set
  the boxes again after it. *)
procedure TPrefsForm.SpecialCallsChanged(Sender: TObject);
begin
   if FSpecialGrid = nil then
      begin
      Exit;
      end;
   if (FSpecialCallChosen <> '') and SpecialCallBoxesAreUntouched and
      (not SpecialCallList.Contains(FSpecialCallChosen)) then
      begin
      FillSpecialCallBoxes('', '');
      end;
   LoadSpecialCallRows;
   (* A call typed here may be listed now, or no longer. *)
   ShowUnsavedWork;
end;

(* The grid from the list as it stands now, one row per entry, with the cursor
  on aSelect, or when that is '' back on the station it was on, if listed. *)
procedure TPrefsForm.LoadSpecialCallRows(const aSelect: string);
var
   lines: TStringList;
   i, at: integer;
   call, note, chosen: string;
begin
   if FSpecialGrid = nil then
      begin
      Exit;
      end;
   chosen := aSelect;
   if (chosen = '') and
      (FSpecialGrid.Row >= 1) and (FSpecialGrid.Row < FSpecialGrid.RowCount) then
      begin
      chosen := UTF8Decode(FSpecialGrid.Cells[0, FSpecialGrid.Row]);
      end;
   lines := TStringList.Create;
   FLoadingSpecialCalls := True;
   try
      SpecialCallList.SaveTo(lines);
      FSpecialGrid.RowCount := lines.Count + 1;
      at := 0;
      for i := 0 to lines.Count - 1 do
         begin
         (* Read by the list's own reader, not by a second splitter here. *)
         SpecialCallEntryParse(string(lines[i]), call, note);
         FSpecialGrid.Cells[0, i + 1] := LclText(call);
         FSpecialGrid.Cells[1, i + 1] := LclText(note);
         if call = chosen then
            begin
            at := i + 1;
            end;
         end;
      if (at = 0) and (lines.Count > 0) then
         begin
         at := 1;
         end;
      if at > 0 then
         begin
         FSpecialGrid.Row := at;
         end;
   finally
      FLoadingSpecialCalls := False;
      lines.Free;
   end;
end;

(* IS THERE NOTHING TYPED TO KEEP? True for empty boxes, for what the program put
  there (a row only looked at, even when its station has since been removed), and
  for an entry the list already holds, note and all. *)
function TPrefsForm.SpecialCallTypedIsStored: boolean;
var
   call, note: string;
begin
   Result := True;
   if FSpecialCallBox = nil then
      begin
      Exit;
      end;
   call := Trim(UTF8Decode(FSpecialCallBox.Text));
   note := Trim(UTF8Decode(FSpecialNoteBox.Text));
   if (call = '') and (note = '') then
      begin
      Exit;
      end;
   if SpecialCallBoxesAreUntouched then
      begin
      Exit;
      end;
   Result := (SpecialCallBase(call) = UnicodeUpperCase(call)) and
             SpecialCallList.Contains(call) and
             (SpecialCallList.NoteOf(call) = note);
end;

(* THE BOXES INTO THE LIST. True when they were taken; False leaves them as
  they are, with the reason under them. *)
function TPrefsForm.KeepTypedSpecialCall: boolean;
var
   text, call: string;
   problem: TSpecialCallProblem;
   saved: boolean;
begin
   Result := False;
   saved := True;
   text := Trim(UTF8Decode(FSpecialCallBox.Text));
   (* A note with no call is an empty entry: joined, the note's first word
     would be read as the call. *)
   if text <> '' then
      begin
      text := Trim(text + ' ' + Trim(UTF8Decode(FSpecialNoteBox.Text)));
      end;
   (* A LISTED CALL TYPED AGAIN WITHOUT ITS NOTE is told it is listed: taking it
     would clear the note unasked. Clearing one is done from its row. *)
   call := SpecialCallBase(text);
   if (Trim(FSpecialNoteBox.Text) = '') and SpecialCallList.Contains(call) and
      (SpecialCallList.NoteOf(call) <> '') and (call <> FSpecialCallChosen) then
      begin
      problem := scpDuplicate;
      end
   else
      begin
      problem := PutSpecialCall(text, call, saved);
      end;
   if problem <> scpNone then
      begin
      if call = '' then
         begin
         call := Trim(UTF8Decode(FSpecialCallBox.Text));
         end;
      FSpecialMessage.Caption := LclText(Format(SSpecialCallsNotKept,
         [SpecialCallProblemText(problem, call)]));
      Exit;
      end;

   Result := True;
   if saved then
      begin
      FSpecialMessage.Caption := '';
      end
   else
      begin
      FSpecialMessage.Caption := LclText(SSpecialCallNotSaved);
      end;
   FillSpecialCallBoxes('', '');
   (* The row just added is the one highlighted, so Remove undoes the add. *)
   LoadSpecialCallRows(call);
   SpotsList.RequestRepaint;
end;

(* A ROW CHOSEN goes into the boxes. *)
procedure TPrefsForm.SpecialCallRowChosen(Sender: TObject);
begin
   if FLoadingSpecialCalls or (FSpecialGrid.Row < 1) or
      (FSpecialGrid.Row >= FSpecialGrid.RowCount) then
      begin
      Exit;
      end;
   FillSpecialCallBoxes(UTF8Decode(FSpecialGrid.Cells[0, FSpecialGrid.Row]),
                        UTF8Decode(FSpecialGrid.Cells[1, FSpecialGrid.Row]));
   FSpecialMessage.Caption := '';
end;

procedure TPrefsForm.SpecialCallRowSelected(Sender: TObject; aCol, aRow: integer);
begin
   SpecialCallRowChosen(Sender);
end;

(* ENTER ADDS and does not reach Save and close; with nothing typed it is left
  alone and presses that button as everywhere else. *)
procedure TPrefsForm.SpecialCallKeyDown(Sender: TObject; var Key: word;
                                        Shift: TShiftState);
begin
   if (Key = VK_RETURN) and (Trim(FSpecialCallBox.Text + FSpecialNoteBox.Text) <> '') then
      begin
      Key := 0;
      SpecialCallAddClick(Sender);
      end;
end;

procedure TPrefsForm.SpecialCallAddClick(Sender: TObject);
begin
   KeepTypedSpecialCall;
   if FSpecialCallBox.CanSetFocus then
      begin
      FSpecialCallBox.SetFocus;
      end;
end;

(* THE CHOSEN ROW'S STATION, BY ITS CALL: nothing else can go with it. *)
procedure TPrefsForm.SpecialCallRemoveClick(Sender: TObject);
var
   saved: boolean;
begin
   if (FSpecialGrid = nil) or (FSpecialGrid.Row < 1) or
      (FSpecialGrid.Row >= FSpecialGrid.RowCount) then
      begin
      Exit;
      end;
   RemoveSpecialCall(UTF8Decode(FSpecialGrid.Cells[0, FSpecialGrid.Row]), saved);
   FSpecialMessage.Caption := '';
   if not saved then
      begin
      FSpecialMessage.Caption := LclText(SSpecialCallNotSaved);
      end;
   (* The rows were read again by SpecialCallsChanged. *)
   FillSpecialCallBoxes('', '');
   SpotsList.RequestRepaint;
end;

(* THE WAY BACK INTO THE BAND PLAN EDITOR, and it is a BUTTON THIS PAGE OWNS
  rather than a control synthesised from a row -- 2026-09-14.

  BAND MAP CUTOFF FREQUENCY and FREQUENCY MEMORY are the two accumulating
  band-plan commands: a config file names each of them once per band, so no
  single edit box can represent one and neither is a setting at all any more
  (uCFG.TryApplyCommandAction). While they were rows, Preferences rendered them
  as ctFreqList and hung an Edit... button off one of them, which is how
  uBandPlanForm kept a live caller after Ctrl-J stopped listing it.

  THAT ROUTE DIED WITH THE ROWS, and a feature reachable only through a table
  entry is a feature one deletion away from being unreachable -- finding F3 in
  docs/BENCH_QUEUE.md is exactly that, once already. So the button is placed
  explicitly, on the Bands page since issue 235 (it was on More settings).

  NOT BOUND, for the reason it never was: the editor writes the whole [BAND
  PLAN] section itself.  Appended to aHost, which grows by one row. *)
procedure TPrefsForm.AddBandPlanRow(const aHost: TPanel);
var
   lbl: TLabel;
   btn: TButton;
   y: integer;
begin
   y := aHost.Height;

   lbl := TLabel.Create(aHost);
   lbl.Parent  := aHost;
   lbl.Caption := SPrefsBandPlanRow;
   lbl.SetBounds(16, y + 4, GENERATED_LABEL_W, 18);

   btn := TButton.Create(aHost);
   btn.Parent  := aHost;
   btn.Name    := 'gen_bandPlanEdit';
   btn.Caption := SPrefsBandPlanEdit;
   btn.OnClick := GeneratedBandPlanClick;
   btn.SetBounds(GENERATED_CTRL_X, y, 90, 24);
   lbl.FocusControl := btn;

   aHost.Height  := y + GENERATED_ROW_H;
   aHost.Visible := True;
end;

(* WHICH GENERATED ROWS NAME A FILE THE OPERATOR MAY BROWSE FOR, and the
  handler each one's button gets; nil for every other key. *)
function TPrefsForm.FileBrowseHandlerFor(const aKey: string): TNotifyEvent;
begin
   Result := nil;
   if UnicodeSameText(aKey, 'files.ctrlj.callHistoryFilename') then
      begin
      Result := GeneratedCallHistoryBrowseClick;
      end
   else if UnicodeSameText(aKey, 'files.ctrlj.initialExchangeFilename') then
      begin
      Result := GeneratedInitialExchangeBrowseClick;
      end;
end;

(* A Browse... button at the right of the row's edit box, which gives up the
  room: the row ends where every generated row ends, inside the page and clear
  of its scroll bar.  As wide as its caption needs (a translation is often
  longer than 'Browse...'), never narrower than the designed Browse buttons. *)
procedure TPrefsForm.AddFileBrowseButton(const aParent: TWinControl; const aEdit: TEdit;
                                         const aSetting: TSettingBase);
const
   BUTTON_MIN_W  = 70;    // the designed Browse buttons
   BUTTON_CHROME = 20;    // the button's own border and padding
   BUTTON_GAP    = 6;
var
   handler: TNotifyEvent;
   btn: TPrefsFileBrowseButton;
   w: integer;
begin
   handler := FileBrowseHandlerFor(aSetting.Key);
   if not Assigned(handler) then
      begin
      Exit;
      end;

   btn := TPrefsFileBrowseButton.Create(aParent);
   btn.Parent := aParent;
   (* NAMED BEFORE IT IS CAPTIONED: TControl.SetName copies the name onto a
     caption that still equals the old name (see AddSettingRows). *)
   btn.Name        := LclText(aEdit.Name + '_browse');
   btn.Caption     := LclText(SPrefsBrowse);
   btn.Edit        := aEdit;
   btn.DialogTitle := aSetting.Caption;
   btn.OnClick     := handler;

   w := Max(BUTTON_MIN_W, TextWidthInFont(btn.Font, btn.Caption) + BUTTON_CHROME);
   aEdit.Width := GENERATED_CTRL_W - w - BUTTON_GAP;
   btn.SetBounds(GENERATED_CTRL_X + GENERATED_CTRL_W - w, aEdit.Top, w, aEdit.Height);
end;

(* The settings TPrefsPlacements puts on aPageTag, in the table's order, with a
  bold heading wherever the placements' group changes to a non-empty one.  A
  placed key the registry does not know is logged, not skipped in silence. *)
function TPrefsForm.AddPlacedRows(const aParent: TWinControl; const aPageTag: NativeInt;
                                  var aY: integer): integer;
var
   i: integer;
   s: TSettingBase;
   rows: array of TSettingBase;
   group: string;
   started: boolean;
begin
   Result  := 0;
   rows    := nil;
   group   := '';
   started := False;
   for i := 0 to PrefsPlacements.Count - 1 do
      begin
      if PrefsPlacements.Page(i) <> aPageTag then
         begin
         Continue;
         end;
      s := FindSetting(PrefsPlacements.Key(i));
      if s = nil then
         begin
         logger.Error('[Prefs] placement names "%s", which is not a registered setting',
                      [PrefsPlacements.Key(i)]);
         Continue;
         end;

      (* A NEW GROUP: the rows so far go out under the old heading first. *)
      if (not started) or (PrefsPlacements.Group(i) <> group) then
         begin
         Result := Result + AddSettingRows(aParent, rows, aY);
         rows   := nil;
         group  := PrefsPlacements.Group(i);
         if group <> '' then
            begin
            AddGroupHeading(aParent, group, aY);
            end;
         started := True;
         end;

      SetLength(rows, Length(rows) + 1);
      rows[High(rows)] := s;
      end;

   Result := Result + AddSettingRows(aParent, rows, aY);
end;

(* A bold group heading at aY, advancing it -- the same look as a block's
  heading.  A gap above it unless it is the first thing in its parent. *)
procedure TPrefsForm.AddGroupHeading(const aParent: TWinControl; const aCaption: string;
                                     var aY: integer);
var
   head: TLabel;
begin
   if aY > 0 then
      begin
      Inc(aY, 6);
      end;
   head := TLabel.Create(aParent);
   head.Parent     := aParent;
   head.Caption    := aCaption;
   head.SetBounds(16, aY, 600, 18);
   head.Font.Style := [fsBold];
   Inc(aY, 26);
end;

(* One label and one control per setting, advancing aY; returns the rows added. *)
function TPrefsForm.AddSettingRows(const aParent: TWinControl;
                                   const aSettings: array of TSettingBase;
                                   var aY: integer): integer;
const
   ROW_H   = GENERATED_ROW_H;
   LABEL_W = GENERATED_LABEL_W;
   CTRL_X  = GENERATED_CTRL_X;
   CTRL_W  = GENERATED_CTRL_W;
var
   lbl: TLabel;
   chk: TCheckBox;
   cbo: TSearchBox;
   edt: TEdit;
   ctl: TWinControl;
   s: TSettingBase;
   n, n2: integer;
   extra: integer;   (* the height a wrapped caption adds to its row *)
   ro: boolean;
begin
   n := 0;

   for s in aSettings do
      begin
      // DISPLAY-ONLY, and it must not be BOUND -- disabling is not enough.
      //
      // A binding is saved by SaveAll whether or not its control is enabled, so
      // a disabled control still writes its text back. For these rows that text
      // is a display form the parser refuses, and Preferences wrote
      // `SINGLE BAND SCORE=All` into tr4w.ini, breaking every later start with
      // "Invalid statement in config file" (2026-08-16). Not binding them is
      // the fix: a row that cannot be edited cannot be saved either.
      //
      // Two kinds qualify: crJ 2/3 (Ctrl-J showed them read-only too), and
      // ctFreqList, which is genuinely MULTI-VALUED and gets an Edit... button
      // below instead.
      //
      (* THE SETTING ITSELF SAYS SO NOW -- 2026-09-14.
        This used to ask uCFG two questions about the row behind the setting:
        was its crJ 2 or 3, and was it a ckList whose spellings could not be
        enumerated. The first is TSettingBase.ReadOnly, set at registration
        and already on the object in hand; the second has no subject left,
        because a token setting registers its own vocabulary and renders as
        an ordinary drop-down. *)
      ro := s.ReadOnly;

      lbl := TLabel.Create(aParent);
      lbl.Parent  := aParent;
      lbl.Caption := s.Caption;
      lbl.SetBounds(16, aY + 4, LABEL_W, 18);

      if ro then
         begin
         edt := TEdit.Create(aParent);
         edt.Parent   := aParent;
         edt.ReadOnly := True;
         edt.Enabled  := False;
         edt.SetBounds(CTRL_X, aY, CTRL_W, 24);
         ApplyAccessibleName(edt, lbl.Caption);   (* Bind names the other rows *)
         ctl := edt;
         end
      else if (s.LegacyCommand <> '') and CFGCommandIsBoolean(s.LegacyCommand) then
         begin
         chk := TCheckBox.Create(aParent);
         chk.Parent  := aParent;
         chk.Caption := '';
         chk.SetBounds(CTRL_X, aY + 2, 24, 22);
         FBindings.Bind(chk, s.Key);
         ctl := chk;
         end
      else if Length(s.AllowedValues) > 0 then
         begin
         cbo := TSearchBox.Create(aParent);   (* the allow-list IS the list *)
         cbo.Parent := aParent;
         cbo.SetBounds(CTRL_X, aY, CTRL_W, 24);
         FBindings.Bind(cbo, s.Key);
         ctl := cbo;
         end
      else
         begin
         edt := TEdit.Create(aParent);
         edt.Parent := aParent;
         edt.SetBounds(CTRL_X, aY, CTRL_W, 24);

         // AN INTEGER ROW GETS AN INTEGER BOX.  This branch is the catch-all --
         // not read-only, not boolean, no allow-list -- and it rendered a plain
         // TEdit for everything, so an integer setting accepted letters. NY4I
         // typed "ewed" into Auto-CQ Delay Time, 2026-08-18.
         //
         // The property's TYPE already says integer, so the panel can just
         // ask rather than the operator being trusted. Same shape as the
         // CFGCommandIsBoolean test above, which is what stops a boolean
         // rendering as a text box that accepts "maybe".
         edt.NumbersOnly := (s.LegacyCommand <> '') and
                            CFGCommandIsInteger(s.LegacyCommand);

         FBindings.Bind(edt, s.Key);
         ctl := edt;

         (* A BLANK CALL HISTORY FILENAME IS NOT "NONE": the loader then reads
           the running contest's own default (LOGDUPE.LoadCallHistoryFile), so
           the empty box says which file that is. *)
         if UnicodeSameText(s.Key, 'files.ctrlj.callHistoryFilename') then
            begin
            edt.TextHint := LclText(ContestCallHistoryFileName);
            end;
         end;

      // PAIRS THE CAPTION TO THE CONTROL, and is how HighlightSearchedRow
      // finds one from the other.  FocusControl is the LCL's own way of saying
      // "this label belongs to that control" -- no parallel array, and a click
      // on the caption now lands in the field as it does everywhere else.
      lbl.FocusControl := ctl;
      // Cancel rebuilds these controls after the constructor's blanket walk.
      // Attach the shared dirty hook to each new control, on every rebuild.
      HookDirtyMarker(ctl);

      if ro then
         begin
         // NOT ON A BAND-PLAN ROW.  It is `ro` for a different reason -- it
         // cannot be represented by one edit box -- and no contest sets it,
         // so that suffix would be a plain lie next to an Edit button.
         if not (ctl is TButton) then
            begin
            lbl.Caption := s.Caption + '   (set by the contest)';
            end;

         // Remembered for the search index. It has no binding, so
         // BuildSearchIndex would never see it -- and a row an operator cannot
         // find is barely better than one that is not there.
         n2 := Length(FDisplayOnlyRows);
         SetLength(FDisplayOnlyRows, n2 + 1);
         FDisplayOnlyRows[n2].Caption     := s.Caption;
         FDisplayOnlyRows[n2].Command     := s.LegacyCommand;
         FDisplayOnlyRows[n2].Control     := ctl;
         FDisplayOnlyRows[n2].SectionTag  := 0;   // resolved in BuildSearchIndex
         FDisplayOnlyRows[n2].SectionName := '';
         end;

      // NAMED: a nameless control is invisible to a bug report and to the
      // PostMessage-driven UI checks. Not PUBLISHED, so Lint-FormFields is
      // untroubled -- it checks published fields against the .lfm.
      //
      // THE NAME GOES ON BEFORE THE CAPTION IS CLEARED, and that order matters:
      // TControl.SetName copies the new Name into Caption when the caption still
      // matches the old name -- which it does on a control created moments ago
      // with both blank. Naming a check box last therefore captioned it
      // `gen_advanced_handLogMode` on screen (NY4I, 2026-08-16). The label to
      // its left already says what it is, so the caption is cleared after.
      ctl.Name := 'gen_' + StringReplace(s.Key, '.', '_', [rfReplaceAll]);
      if ctl is TCheckBox then
         begin
         TCheckBox(ctl).Caption := '';
         end;
      if ro then
         begin
         (* After the name too: a blank one showed the control's own name. *)
         edt.Text := s.AsText;   // straight from the setting, never bound
         end;

      (* AFTER THE NAME: the button is named from its edit's. *)
      if (not ro) and (ctl is TEdit) then
         begin
         AddFileBrowseButton(aParent, TEdit(ctl), s);
         end;

      (* A CAPTION WIDER THAN ITS COLUMN WRAPS, AND ITS ROW GROWS (issue 304).
        The label is AutoSize, so a long caption ran under the control at
        CTRL_X and lost its end -- the band map's "Color of the M on a spot
        whose multiplier wants a backup" did at the default font, and a
        translation can do it anywhere. Measured after the caption is final
        (the read-only suffix above), against the column it is given; the
        rows are laid out before any handle exists, so the measurement is the
        bitmap canvas's, not the label's own. A caption that fits is left
        exactly as it was. *)
      extra := 0;
      if TextWidthInFont(lbl.Font, lbl.Caption) > LABEL_W then
         begin
         lbl.AutoSize := False;
         lbl.WordWrap := True;
         lbl.SetBounds(16, aY + 4, LABEL_W,
                       WrappedTextHeight(lbl.Font, lbl.Caption, LABEL_W));
         extra := Max(0, lbl.Top + lbl.Height + 4 - (aY + ROW_H));
         end;

      Inc(n);
      Inc(aY, ROW_H + extra);
      end;

   Result := n;
end;

procedure TPrefsForm.BuildSearchIndex;
var
   i, n, k: integer;
   b: TSettingBinding;
   s: TSettingBase;
   ctl: TWinControl;
   panel: TControl;
begin
   FSearchIndexBuilt := True;
   SetLength(FSearchIndex, 0);
   FSearchIndexFaults := '';
   (* Made here, before any early exit, so RunSearch always has a ranker
     (an empty one when there is nothing to index). *)
   if FSearchRanker = nil then
      begin
      FSearchRanker := TPrefsSearchIndex.Create;
      end;
   FSearchRanker.Clear;
   if FBindings = nil then
      begin
      Exit;
      end;

   n := 0;
   SetLength(FSearchIndex, FBindings.Count);
   for i := 0 to FBindings.Count - 1 do
      begin
      b := FBindings.Item(i);
      if b = nil then
         begin
         Continue;
         end;

      s   := FindSetting(b.Key);
      ctl := b.Control;
      if (s = nil) or (ctl = nil) then
         begin
         Continue;
         end;

      panel := SectionPanelFor(ctl);
      if panel = nil then
         begin
         Continue;
         end;

      FSearchIndex[n].Caption    := s.Caption;
      FSearchIndex[n].Command    := s.LegacyCommand;
      FSearchIndex[n].SectionTag := panel.Tag;
      FSearchIndex[n].Control    := ctl;

      // The section's path in the nav tree, so a hit says where it lives and
      // the operator LEARNS the layout instead of depending on search for ever.
      FSearchIndex[n].SectionName := SectionPathOf(panel.Tag);

      Inc(n);
      end;
   SetLength(FSearchIndex, n);

   // THE HAND-WIRED PANELS, added 2026-08-16 (NY4I: "make sure I can search and
   // find every one of these").
   //
   // The comment that used to sit here said the shortfall was logged and left:
   // the Station panel and its neighbours call ApplyAndStoreCommand directly,
   // so they are not in FBindings and were invisible to search. In practice
   // that meant MY CALL and MY GRID could not be found -- two of the first
   // things anyone looks for.
   //
   // StationFields already pairs each command with its control, which is
   // everything an index entry needs, so this is a second pass over that list
   // rather than a second source of truth. The caption comes from the control's
   // own label where there is one, and falls back to the command spelling,
   // which is what an operator types anyway.
   AddStationFieldsToSearchIndex(n);

   // The generated DISPLAY-ONLY rows, which have no binding by design (a bound
   // row is a saved row, and these must never be written back -- see
   // AddGeneratedRows). Collected when they were created; the section tag is
   // resolved here, once they are parented.
   for k := Low(FDisplayOnlyRows) to High(FDisplayOnlyRows) do
      begin
      panel := SectionPanelFor(FDisplayOnlyRows[k].Control);
      if panel = nil then
         begin
         Continue;
         end;
      SetLength(FSearchIndex, n + 1);
      FSearchIndex[n] := FDisplayOnlyRows[k];
      FSearchIndex[n].SectionTag  := panel.Tag;
      FSearchIndex[n].SectionName := SectionPathOf(panel.Tag);
      Inc(n);
      end;

   SetLength(FSearchIndex, n);

   (* THE HELP TEXT, so a question can be answered from a description (issue
     396). Prepared once here, not per keystroke. The tooltip's own source:
     the command's help in the UI language over English, '' where there is
     none -- and in a dev tree with no help\ folder that is every row. *)
   if FCommandHelp <> nil then
      begin
      for k := 0 to n - 1 do
         begin
         if FSearchIndex[k].Command <> '' then
            begin
            FSearchIndex[k].HelpWords :=
               PrefsHelpWords(FCommandHelp.Describe(FSearchIndex[k].Command));
            end;
         end;
      end;

   (* THE RANKER'S ROWS, one per index entry and in the same order, so a
     ranked row's Index is the entry's. Folded here, once, not per keystroke.
     Keywords rank as the command does: below the caption the row shows. *)
   for k := 0 to n - 1 do
      begin
      FSearchRanker.Add(FSearchIndex[k].Caption,
                        Trim(FSearchIndex[k].Command + ' ' + FSearchIndex[k].Keywords),
                        FSearchIndex[k].HelpWords);
      end;

   logger.Info('[Prefs] search index: %d entries (%d registered setting(s) exist)',
               [n, SettingCount]);
end;

// One index entry for a hand-wired control -- one that edits a CFGCA command
// directly rather than through a binding, so BuildSearchIndex's own loop cannot
// see it.
//
// A call that produces NO ROW -- a nil control, a control on no section panel,
// a store-backed control with no text -- is a fault, not a skip: the index is
// built lazily, after every page exists, so each of those is a setting an
// operator cannot find. NoteSearchIndexFault logs it at Warn and
// uTestPrefsPlacement fails on it.
(* THE THIRD CLASS OF SETTING, which the index could not see at all.

  BuildSearchIndex walks FBindings; AddHandWiredToSearchIndex covers controls
  that edit a CFGCA command directly. A control loaded from the STORE --
  chkTCIServer reads FStore.TCIServerEnabled -- is neither, and could not be
  registered even by someone who remembered, because that routine takes a
  COMMAND STRING and there is no command.

  NY4I found it the way an operator would, 2026-08-30: "when I searched for TCI,
  I was not offered any config option but there is clearly an Enable the TCI
  Server option."

  THE CAPTION, when none is passed, is what the operator sees: a check box's
  own, else the caption of the label paired with the control by FocusControl
  (CaptionOfLabelFor, the LCL's own label-to-input link), '&' and a trailing
  ':' dropped (AccessibleNameFromCaption). So it cannot drift from the screen.
  A control with neither text was silently left out until 2026-12-19 -- the
  Log level, Continent and TCI "Stop transmitting after" boxes were
  unfindable that way -- and is a fault now. Command is left EMPTY on purpose:
  it is the legacy-name lookup key, and inventing one would make
  ShowPreferencesForCommand answer for a command that does not exist; a legacy
  spelling an operator may type goes in aKeywords. *)
procedure TPrefsForm.AddStoreBackedToSearchIndex(var aN: integer;
                                                 const aControl: TWinControl;
                                                 const aCaption: string = '';
                                                 const aKeywords: string = '');
var
   panel: TControl;
   text: string;
begin
   if aControl = nil then
      begin
      NoteSearchIndexFault(nil, 'a store-backed index call names no control');
      Exit;
      end;
   panel := SectionPanelFor(aControl);
   if panel = nil then
      begin
      NoteSearchIndexFault(aControl, 'is on no section page');
      Exit;
      end;

   text := aCaption;
   if (text = '') and (aControl is TCustomCheckBox) then
      begin
      text := AccessibleNameFromCaption(aControl.Caption);
      end;
   if text = '' then
      begin
      text := AccessibleNameFromCaption(CaptionOfLabelFor(aControl));
      end;
   if text = '' then
      begin
      NoteSearchIndexFault(aControl, 'has no caption and no label with FocusControl ' +
                                     'naming it -- pass its caption');
      Exit;
      end;

   SetLength(FSearchIndex, aN + 1);
   FSearchIndex[aN].Caption     := text;
   FSearchIndex[aN].Command     := '';
   FSearchIndex[aN].Keywords    := aKeywords;
   FSearchIndex[aN].SectionTag  := panel.Tag;
   FSearchIndex[aN].Control     := aControl;
   FSearchIndex[aN].SectionName := SectionPathOf(panel.Tag);
   Inc(aN);
end;

procedure TPrefsForm.AddHandWiredToSearchIndex(var aN: integer;
                                               const aCommand: string;
                                               const aControl: TWinControl);
var
   target: TWinControl;
   panel: TControl;
begin
   if aControl = nil then
      begin
      NoteSearchIndexFault(nil, aCommand + ': the index call names no control');
      Exit;
      end;

   target := aControl;
   if FStore.ExternalLoggers.Present and
      ((aControl = cbxLoggerType) or (aControl = chkLoggerEnabled) or
       (aControl = edtLoggerAddress) or (aControl = edtLoggerPort)) then
      begin
      // Migrated settings are edited through the definition library.
      target := btnAddExternalLogger;
      end;

   (* THE SAME TOOLTIP A BOUND CONTROL GETS. This list is the one place that
     pairs a hand-wired control with its command name (Lint-SearchIndex
     keeps it complete), so it is where those controls get their help. *)
   ApplyCommandHelpHint(target, FCommandHelp, aCommand);

   (* AND THE SAME ACCESSIBLE NAME (issue 278), from the label paired with the
     control in the .lfm. Not on a redirected target: the Add button is not
     named after the logger field it stands in for. *)
   if target = aControl then
      begin
      ApplyAccessibleName(aControl, CaptionOfLabelFor(aControl));
      end;

   panel := SectionPanelFor(target);
   if panel = nil then
      begin
      NoteSearchIndexFault(target, aCommand + ': is on no section page');
      Exit;
      end;

   SetLength(FSearchIndex, aN + 1);
   FSearchIndex[aN].Caption     := aCommand;
   FSearchIndex[aN].Command     := aCommand;
   FSearchIndex[aN].SectionTag  := panel.Tag;
   FSearchIndex[aN].Control     := target;
   FSearchIndex[aN].SectionName := SectionPathOf(panel.Tag);
   Inc(aN);
end;

procedure TPrefsForm.NoteSearchIndexFault(const aControl: TControl; const aWhy: string);
var
   name: string;
begin
   name := '<nil>';
   if aControl <> nil then
      begin
      name := string(aControl.Name);
      end;
   (* ONCE PER CONTROL: the index is built once per form (FSearchIndexBuilt),
     and each call site names its control once. *)
   logger.Warn('[Prefs] search index: %s %s -- it cannot be found by search',
               [name, aWhy]);
   FSearchIndexFaults := FSearchIndexFaults + name + ' ' + aWhy + LineEnding;
end;

function TPrefsForm.SectionPathOf(const aTag: NativeInt): string;
var
   node: TTreeNode;
begin
   (* The tree's own nodes, leaf up: 'Hardware > CW keyers'. A top-level page
     is its own caption. *)
   Result := '';
   node := NavItemForTag(aTag);
   while node <> nil do
      begin
      if Result = '' then
         begin
         Result := node.Text;
         end
      else
         begin
         Result := node.Text + SEARCH_PATH_SEPARATOR + Result;
         end;
      node := node.Parent;
      end;
end;

// Every hand-wired panel's settings, so search covers them too.
//
// These panels call ApplyAndStoreCommand / FStore.CommandValue directly and are
// invisible to FBindings -- BuildSearchIndex said so in its own comment for
// months. Station was added first; NY4I then searched "external", found
// nothing, and landed on the External Software placeholder (2026-08-16), which
// is what this list is for.
//
// IT IS A HAND-KEPT LIST AND THAT IS A KNOWN COST. The right end state is for
// these panels to bind like the rest, at which point this routine deletes
// itself. Until then a missing line here costs searchability, not correctness,
// and Lint-FormFields will not catch it -- so add to this when adding to a
// hand-wired panel.
procedure TPrefsForm.AddStationFieldsToSearchIndex(var aN: integer);
var
   f: TStationField;
begin
   for f in StationFields do
      begin
      AddHandWiredToSearchIndex(aN, f.Command, f.Edit);
      end;

   // --- WSJT-X (page tag NAV_WSJTX) ---
   { Searchable at last. It never was: the hand-wired list below covers WSJT-X,
     the external logger and MMTTY, and SPOT COLLECTOR ENABLED was simply not on
     it -- so "spot collector" found nothing while the setting sat in plain
     sight on the DX Cluster page. }
   { The TCI server page. Store-backed, so these go through the other route.
     Captions come from the controls themselves. }
   AddStoreBackedToSearchIndex(aN, chkTCIServer);
   AddStoreBackedToSearchIndex(aN, chkTCIBindAll);
   AddStoreBackedToSearchIndex(aN, chkTCIDebug);
   AddStoreBackedToSearchIndex(aN, edtTCIPort, 'TCI server port');

   AddHandWiredToSearchIndex(aN, 'SPOT COLLECTOR ENABLED',      chkSpotCollector);

   AddHandWiredToSearchIndex(aN, 'WSJT-X ENABLED',               chkWSJTXEnabled);
   AddHandWiredToSearchIndex(aN, 'WSJT-X RADIO CONTROL ENABLED', chkWSJTXRadioControl);
   AddHandWiredToSearchIndex(aN, 'WSJT-X SEND HIGHLIGHTS',       chkWSJTXHighlights);
   AddHandWiredToSearchIndex(aN, 'WSJT-X BROADCAST PORT',        edtWSJTXPort);
   AddHandWiredToSearchIndex(aN, 'WSJT-X MULTICAST GROUP',       edtWSJTXMulticast);

   // --- External logger (page tag NAV_EXTERNALLOGGER) ---
   AddHandWiredToSearchIndex(aN, 'EXTERNAL LOGGER',         cbxLoggerType);
   AddHandWiredToSearchIndex(aN, 'EXTERNAL LOGGER ENABLED', chkLoggerEnabled);
   AddHandWiredToSearchIndex(aN, 'EXTERNAL LOGGER ADDRESS', edtLoggerAddress);
   AddHandWiredToSearchIndex(aN, 'EXTERNAL LOGGER PORT',    edtLoggerPort);

   // --- MMTTY (page tag NAV_MMTTY) ---
   AddHandWiredToSearchIndex(aN, 'DIGITAL PROGRAM PATH',   edtMMTTYEngine);

   { EVERYTHING BELOW WAS INVISIBLE TO THE SEARCH BOX until 2026-08-31.

     These controls all SAVE correctly -- they write a CFGCA command directly
     through ApplyIfChanged/SetCommandBool, or they are backed by a store
     property -- so nothing was losing data. They simply had no registration,
     and the index is built only from FBindings plus the two lists here, so an
     operator searching for "band map decay" or "main font" got nothing while
     the setting sat in plain sight on its page.

     Lint-SearchIndex now fails the build if a designed control on a section
     panel reaches neither the bindings nor this list, so the next one cannot
     be forgotten silently. }

   // --- layAppearance ---
   (* BOLD FONT FIRST: both land on the font summary, and the later call's
     tooltip wins, so the box wears MAIN FONT's help. The Choose... button
     gets the same help in ApplyUnboundFieldHelp. *)
   AddHandWiredToSearchIndex(aN, 'BOLD FONT',                         edtFontFace);
   AddHandWiredToSearchIndex(aN, 'MAIN FONT',                         edtFontFace);
   AddHandWiredToSearchIndex(aN, 'FONT SIZE',                         spnFontSize);

   // --- layBackup ---
   AddHandWiredToSearchIndex(aN, 'BACKUP LOG FREQUENCY',              edtBackupEvery);
   AddHandWiredToSearchIndex(aN, 'BACKUP DESTINATION',                edtBackupFile);

   // --- layBandMap ---
   AddHandWiredToSearchIndex(aN, 'BAND MAP ALL BANDS',                chkBandMapAllBands);
   AddHandWiredToSearchIndex(aN, 'BAND MAP ALL MODES',                chkBandMapAllModes);
   AddHandWiredToSearchIndex(aN, 'BAND MAP DISPLAY CQ',               chkBandMapCQ);
   AddHandWiredToSearchIndex(aN, 'BAND MAP CALL WINDOW ENABLE',       chkBandMapCallWindow);
   AddHandWiredToSearchIndex(aN, 'BAND MAP DUPE DISPLAY',             chkBandMapDupes);
   AddHandWiredToSearchIndex(aN, 'BAND MAP DISPLAY GHZ',              chkBandMapGHz);
   AddHandWiredToSearchIndex(aN, 'BAND MAP FILTER OUT DIGITAL',       chkBandMapFilterDigital);
   AddHandWiredToSearchIndex(aN, 'BAND MAP CENTER ON RADIO',          chkBandMapCenterOnRadio);
   AddHandWiredToSearchIndex(aN, 'BAND MAP SORT BY BEAM HEADING',     chkBandMapSortByBeam);
   AddHandWiredToSearchIndex(aN, 'BAND MAP MULTS ONLY',               chkBandMapMultsOnly);
   AddHandWiredToSearchIndex(aN, 'BAND MAP SO2R DISPLAY',             chkBandMapSO2R);
   AddHandWiredToSearchIndex(aN, 'BAND MAP DECAY TIME',               edtBandMapDecay);
   AddHandWiredToSearchIndex(aN, 'BAND MAP GUARD BAND',               edtBandMapGuard);
   AddHandWiredToSearchIndex(aN, 'BAND MAP DISPLAY LIMIT',            edtBandMapLimit);

   // --- laySO2RBox ---
   AddHandWiredToSearchIndex(aN, 'YCCC SO2R ENABLE',                  chkYCCCSO2R);
   AddHandWiredToSearchIndex(aN, 'YCCC HEADPHONE LATCH',             chkLatch);
   AddHandWiredToSearchIndex(aN, 'YCCC SPLIT STEREO',                chkSplitStereo);

   // --- DX Cluster > Special calls ---
   (* A LIST, NOT A SETTING, so nothing indexed it: "special" offered the
     colour and the bonus switch and not the list itself (NY4I, 2026-12-21).
     The hit lands in the Call box, where the next call is typed. *)
   AddStoreBackedToSearchIndex(aN, FSpecialCallBox, SSpecialCallsHeading,
                               SPECIAL_CALLS_SEARCH_WORDS);

   // --- layKeyers ---
   (* THE KEYER LIBRARY IS A LIST, NOT A SETTING, so nothing indexed it and
     "winkey" found nothing (issue 264).  One row for the list, answering to
     the device names and to every WinKeyer setting the keyer editor holds --
     that editor is a separate form, not built while Preferences is open, so
     its captions cannot be indexed where they are.  The device names are a
     constant, so no translation can drop them; the settings' words are the
     resourcestring, so an operator finds them in his own language. *)
   AddStoreBackedToSearchIndex(aN, lstKeyers, SPrefsSearchCWKeyers,
                               KEYER_SEARCH_DEVICE_WORDS + ' ' + SPrefsSearchWinKeyerSettings);

   // --- layRadios ---
   (* THE SAME FOR THE RADIO LIBRARY (issue 485): "poll" found only the
     paddle page's "Stop polling the radio while transmitting", because Poll
     this radio, the poll rate, the keyer port and the keyer DTR and RTS lines
     are fields of a radio definition, edited in the radio editor.  That is a
     separate form, built per radio, so a hit cannot open it on a field -- it
     would first have to choose a radio, and there may be none or several.
     One row lands on the list, where Edit... opens the chosen radio. *)
   AddStoreBackedToSearchIndex(aN, lstRadios, SPrefsSearchRadioEditor,
                               RADIO_EDITOR_SEARCH_WORDS + ' ' +
                               RS_OPERATING_CTRLJ_FREQUENCYPOLLRATE + ' ' +
                               SPrefsSearchRadioEditorSettings);

   // --- layLogging ---
   AddStoreBackedToSearchIndex(aN, cbxLogLevel);
   AddStoreBackedToSearchIndex(aN, chkHamLibAsyncOnly);
   AddStoreBackedToSearchIndex(aN, chkHamLibDebug);
   AddStoreBackedToSearchIndex(aN, chkHamLibTrace);
   AddStoreBackedToSearchIndex(aN, chkTelnetDebug);

   // --- layNetwork ---
   AddHandWiredToSearchIndex(aN, 'SERVER AUTO SYNCHRONIZE LOG ON CONNECT', chkNetAutoSync);
   AddHandWiredToSearchIndex(aN, 'SERVER ADDRESS',                    edtNetAddress);
   AddHandWiredToSearchIndex(aN, 'COMPUTER ID',                       edtNetComputerID);
   AddHandWiredToSearchIndex(aN, 'SERVER PASSWORD',                   edtNetPassword);
   AddHandWiredToSearchIndex(aN, 'SERVER PORT',                       edtNetPort);
   AddHandWiredToSearchIndex(aN, 'SERVER TAILCAT ADDRESS',            edtNetTailcat);
   AddHandWiredToSearchIndex(aN, 'SERVER USE TAILCAT',                chkNetUseTailcat);

   // --- laySCP ---
   AddHandWiredToSearchIndex(aN, 'SCP MINIMUM LETTERS',               cbxSCPMinLetters);
   AddHandWiredToSearchIndex(aN, 'SCP COUNTRY STRING',                edtSCPCountry);

   // --- layStation ---
   (* THE STATION BOXES ARE INDEXED ONCE, by the StationFields loop at the top
     of this routine. A second, literal list of the same nineteen calls stood
     here until 2026-12-19 and put every MY ... row in the results twice
     (Lint-SearchIndex reads StationFields' MakeStationField pairs now). The
     continent is not a station field; its caption is its label's. *)
   AddStoreBackedToSearchIndex(aN, cbxMyContinent);

   // --- layTCIServer ---
   (* Its caption is its label's ('Stop transmitting after'); the store's
     legacy spelling is a keyword, so 'tci max' finds it. *)
   AddStoreBackedToSearchIndex(aN, edtTCIMaxTx, '', 'TCI MAX TX SECONDS');
end;

procedure TPrefsForm.RunSearch(const aNeedle: string);
var
   i, count: integer;
   ranked: TPrefsRankedRows;
   question: TPrefsQuestion;
begin
   (* Not before the constructor has made the overlay (an OnChange while the
     form streams would get here). *)
   if (FSearchGrid = nil) or (FSearchPanel = nil) then
      begin
      Exit;
      end;
   if not FSearchIndexBuilt then
      begin
      BuildSearchIndex;
      end;

   SetLength(FSearchHits, 0);
   if Trim(aNeedle) = '' then
      begin
      FSearchGrid.RowCount := 0;   // the grid's rows are FSearchHits', always
      HideSearchResults;
      Exit;
      end;

   (* A PLAIN QUESTION IS ANSWERED TOO (issue 396): parsed once, every row
     scored and ORDERED by uPrefsSearch's one ranker (the order and its
     tie-break are stated on TPrefsSearchIndex; uTestPrefsSearch pins them
     over the real registry). Anything the old all-words search found is
     still found, above the rest; the word lists are the UI language's, over
     English. The ranker's rows are FSearchIndex's, in the same order. *)
   question := TPrefsQuestion.Create(aNeedle, SPrefsSearchFillerWords,
                                     PrefsLocalRelatedGroups);
   try
      ranked := FSearchRanker.Rank(question);
   finally
      question.Free;
   end;
   count := Length(ranked);
   SetLength(FSearchHits, count);
   for i := 0 to count - 1 do
      begin
      FSearchHits[i].Score := ranked[i].Score;
      FSearchHits[i].Entry := ranked[i].Index;
      end;

   (* EVERY HIT INTO THE GRID'S CELLS, row i being FSearchHits[i]. No cap:
     the grid scrolls, and the footer says how many there are. *)
   FSearchGrid.BeginUpdate;
   try
      FSearchGrid.RowCount := count;
      for i := 0 to count - 1 do
         begin
         FSearchGrid.Cells[SEARCH_COL_CAPTION, i] :=
            LclText(FSearchIndex[FSearchHits[i].Entry].Caption);
         FSearchGrid.Cells[SEARCH_COL_WHERE, i] :=
            LclText(FSearchIndex[FSearchHits[i].Entry].SectionName);
         end;
   finally
      FSearchGrid.EndUpdate;
   end;
   if count > 0 then
      begin
      FSearchGrid.TopRow := 0;
      FSearchGrid.Row    := 0;
      end;

   (* SHOWN EVEN WITH NO HIT: the footer then says so, where a silent close
     read as a search that had not run. *)
   FSearchPanel.Visible := True;
   FSearchPanel.BringToFront;
   LayOutSearchOverlay;
end;

procedure TPrefsForm.LayOutSearchOverlay;
var
   count, rowH, frame, footerH, room, shown, gridW, whereW, panelH: integer;
begin
   count := FSearchGrid.RowCount;
   rowH  := FSearchGrid.DefaultRowHeight;
   if rowH < 1 then
      begin
      rowH := Scale96ToForm(SEARCH_ROW_HEIGHT_96);
      end;

   (* The panel's border, measured once it has a window; before that (a test
     that never shows the form) a stated allowance. *)
   frame := Scale96ToForm(4);
   if FSearchPanel.HandleAllocated and (FSearchPanel.Height > FSearchPanel.ClientHeight) then
      begin
      frame := FSearchPanel.Height - FSearchPanel.ClientHeight;
      end;
   footerH := TextHeightInFont(FSearchStatus.Font, 'Ag') +
              (2 * Scale96ToForm(SEARCH_FOOTER_PAD_96));

   (* AS TALL AS THE HITS, UP TO WHAT FITS BELOW THE BOX, with the footer's
     line kept free; beyond that the grid scrolls. *)
   room := ClientHeight - FSearchPanel.Top - Scale96ToForm(SEARCH_BOTTOM_MARGIN_96) -
           frame - footerH;
   FSearchFitRows := Max(1, room div rowH);
   shown := Min(count, FSearchFitRows);

   if count = 0 then
      begin
      FSearchStatus.Caption := SPrefsSearchNoMatch;
      end
   else if count > FSearchFitRows then
      begin
      FSearchStatus.Caption := Format(SPrefsSearchMoreMatches, [count]);
      end
   else
      begin
      FSearchStatus.Caption := '';
      end;
   FSearchStatus.Visible := FSearchStatus.Caption <> '';
   FSearchGrid.Visible   := count > 0;

   panelH := frame;
   if shown > 0 then
      begin
      (* Two pixels over the rows, so a row that fits never shows a bar. *)
      panelH := panelH + (shown * rowH) + 2;
      end;
   if FSearchStatus.Visible then
      begin
      panelH := panelH + footerH;
      end;
   FSearchPanel.Height := panelH;

   (* THE COLUMNS: Where as wide as its widest path (at most half), the
     caption the rest. The scroll bar's width is always kept out, so the
     columns do not move when it comes and goes. *)
   gridW  := FSearchPanel.Width - frame - Scale96ToForm(SEARCH_BAR_ALLOWANCE_96);
   whereW := Max(Scale96ToForm(SEARCH_WHERE_MIN_96),
                 WidestText(FSearchGrid.Font, FSearchGrid.Cols[SEARCH_COL_WHERE]) +
                 Scale96ToForm(SEARCH_CELL_PAD_96));
   whereW := Min(whereW, gridW div 2);
   FSearchGrid.ColWidths[SEARCH_COL_WHERE]   := Max(1, whereW);
   FSearchGrid.ColWidths[SEARCH_COL_CAPTION] := Max(1, gridW - whereW);
end;

procedure TPrefsForm.MoveSearchRow(const aDelta: integer);
var
   target: integer;
begin
   if FSearchGrid.RowCount = 0 then
      begin
      Exit;
      end;
   target := FSearchGrid.Row + aDelta;
   if target < 0 then
      begin
      target := 0;
      end;
   if target > FSearchGrid.RowCount - 1 then
      begin
      target := FSearchGrid.RowCount - 1;
      end;
   (* The grid scrolls the row into view itself. *)
   FSearchGrid.Row := target;
end;

procedure TPrefsForm.HideSearchResults;
begin
   if FSearchPanel <> nil then
      begin
      FSearchPanel.Visible := False;
      end;
end;

function TPrefsForm.SearchRowOf(const aNeedle: string; const aControl: TWinControl): integer;
var
   i: integer;
begin
   (* RunSearch itself, and then the GRID'S rows -- the rows the operator
     would be shown, in their order. *)
   Result := -1;
   RunSearch(aNeedle);
   for i := 0 to Min(FSearchGrid.RowCount, Length(FSearchHits)) - 1 do
      begin
      if FSearchIndex[FSearchHits[i].Entry].Control = aControl then
         begin
         Result := i;
         Break;
         end;
      end;
   HideSearchResults;
end;

function TPrefsForm.SearchFinds(const aNeedle: string; const aControl: TWinControl): boolean;
var
   row: integer;
begin
   row := SearchRowOf(aNeedle, aControl);
   Result := (row >= 0) and (row < FSearchFitRows);
end;

function TPrefsForm.SearchIndexCount: integer;
begin
   if not FSearchIndexBuilt then
      begin
      BuildSearchIndex;
      end;
   Result := Length(FSearchIndex);
end;

function TPrefsForm.SearchIndexEntry(const aIndex: integer): TPrefsSearchEntry;
begin
   Result := FSearchIndex[aIndex];
end;

function TPrefsForm.SearchIndexFaults: string;
begin
   if not FSearchIndexBuilt then
      begin
      BuildSearchIndex;
      end;
   Result := FSearchIndexFaults;
end;

function TPrefsForm.LoadedCommandValue(const aCommand: string; out aValue: string): boolean;
begin
   (* See the declaration. The same test ApplyIfChanged makes. *)
   aValue := '';
   Result := (FLoaded <> nil) and (FLoaded.IndexOfName(AnsiString(aCommand)) >= 0);
   if Result then
      begin
      aValue := string(FLoaded.Values[AnsiString(aCommand)]);
      end;
end;

// Select the section that owns aControl, then focus aControl itself.
//
// Extracted from ActivateSearchHit so the deep link (ControlForCommand, below)
// and a search hit reach a setting by exactly ONE code path.  Two copies of
// "select the page, then focus the field" would drift, and the drift would show
// up as a deep link that lands on the right page with nothing focused --
// visible only to whoever tried it.
procedure TPrefsForm.FocusControlOnItsSection(const aControl: TWinControl);
var
   panel: TControl;
   navItem: TTreeNode;
begin
   if aControl = nil then
      begin
      Exit;
      end;

   // Select the NAV ITEM rather than showing the panel directly, so the tree
   // agrees with what is on screen and tvNavChange does the switching. One code
   // path, the same one a click uses.
   panel := SectionPanelFor(aControl);
   if panel <> nil then
      begin
      navItem := NavItemForTag(panel.Tag);
      if navItem <> nil then
         begin
         navItem.Selected := True;
         end;
      end;

   // FOCUS THE CONTROL, not merely the page it lives on. That is the difference
   // between "here is the section, go hunting" and "here it is" -- and it is the
   // part Windows Settings itself does not do.
   //
   // CanFocus is False while the panel is still hidden, which is why this runs
   // AFTER the nav selection above and not before it.
   // FOCUS IS DEFERRED, and it has to be.
   //
   // Measured (2026-08-17): calling SetFocus here does nothing at all --
   //    focus edtMyGrid: visible=True enabled=True canfocus=False -> active=edtSearch
   // The control is visible and enabled, but CanFocus is still False because the
   // panel was made visible microseconds ago in this same message and its parent
   // chain is not realised yet.  So the guarded call was skipped silently and
   // focus stayed in the search box -- which is exactly what NY4I saw.
   //
   // A search hit had a second problem on top: ActivateSearchHit ran inside the
   // result list's OnClick, and the LCL restores focus to the clicked control
   // after the handler returns, undoing anything set during it. (The list is a
   // csNoFocus grid now, activated from OnMouseUp; the deferral still serves
   // the first problem.)
   //
   // QueueAsyncCall runs after the current message is finished, by which time
   // the panel is real and the click is over.  Both problems, one mechanism.
   FPendingFocus := aControl;
   // A ONE-SHOT TIMER, and the two simpler things were tried first and measured.
   //
   // Application.QueueAsyncCall never ran: the LCL drains that queue from
   // TApplication.Idle, and TR4W runs its OWN GetMessage loop and never calls
   // Application.Run, so nothing drains it.  A message posted straight to the
   // form's handle did not arrive either.  A TTimer becomes SetTimer/WM_TIMER,
   // which is the mechanism the rest of TR4W already relies on and which its
   // loop demonstrably dispatches (QuickDisplay uses exactly that).
   //
   // Interval 1: as soon as the current message is finished, not later.
   if FFocusTimer = nil then
      begin
      FFocusTimer := TTimer.Create(Self);
      FFocusTimer.Enabled  := False;
      FFocusTimer.Interval := 15;
      FFocusTimer.OnTimer  := FocusTimerTick;
      end;
   FFocusTries := 0;
   FFocusTimer.Enabled := True;
end;

// The second half of FocusControlOnItsSection -- see the comment there.
// Bring a control into view inside whatever scrolling container holds it.
//
// The INNERMOST one: a generated page is a TScrollBox inside layContent inside
// the form, and scrolling the form instead of the box would move the wrong
// thing.  Nothing to do when there is no scrolling ancestor, which is the case
// for a control sitting on a designed panel that fits.
procedure TPrefsForm.ScrollControlIntoView(const aControl: TControl);
var
   p: TWinControl;
   sc: TScrollingWinControl;
   pos: integer;
begin
   if aControl = nil then
      begin
      Exit;
      end;

   p := aControl.Parent;
   while p <> nil do
      begin
      if p is TScrollingWinControl then
         begin
         sc  := TScrollingWinControl(p);
         pos := sc.VertScrollBar.Position;

         // ONLY IF IT IS NOT ALREADY VISIBLE.  Scrolling a setting that is
         // already on screen would move the page under the operator for no
         // reason.
         if (aControl.Top < pos) or
            (aControl.Top + aControl.Height > pos + p.Height) then
            begin
            // NEAR THE TOP, not the minimum scroll.  ScrollInView moves just
            // far enough, which leaves a searched row jammed against the bottom
            // edge -- measured at top=664 in a 572-high box, scrolled to 117,
            // so the row sat on the last pixel.  Landing it a little below the
            // top is where the eye goes and shows what follows it.
            sc.VertScrollBar.Position := Max(0, aControl.Top - FOUND_ROW_MARGIN);
            logger.Debug('[Prefs] scrolled to %s (top=%d, scroll %d -> %d, view=%d)',
                         [aControl.Name, aControl.Top, pos,
                          sc.VertScrollBar.Position, p.Height]);
            end;
         Exit;
         end;
      p := p.Parent;
      end;
end;

(* THE PAGE FOLLOWS THE FOCUS. The LCL does not scroll a TScrollBox to the
  control Tab reaches, so on a page taller than the window the focus went out
  of sight (Main Callsign, GUI test 2026-12-21). Every page, not that field.
  NOT WHILE A MOUSE BUTTON IS DOWN: a control that is clicked is on screen, and
  moving the page under the pointer would put the click on another one. *)
procedure TPrefsForm.ActiveControlMoved(Sender: TObject; LastControl: TControl);
var
   focused, p: TWinControl;
begin
   focused := Screen.ActiveControl;
   if (focused = nil) or (not layContent.IsParentOf(focused)) or
      (GetKeyState(VK_LBUTTON) < 0) then
      begin
      Exit;
      end;
   p := focused.Parent;
   while (p <> nil) and (p <> layContent) do
      begin
      if p is TScrollBox then
         begin
         TScrollBox(p).ScrollInView(focused);
         Exit;
         end;
      p := p.Parent;
      end;
end;

// BOUNDED RETRY, not a single shot.
//
// One tick was enough when the hit was already on the visible page, and not
// enough when it was on another (NY4I, 2026-08-17: "if I was already on the
// panel ... the cursor does go to the field.  But if I was on a different one,
// then the cursor stays in the searchbox").  Two things can still be in flight
// 1 ms after a search hit changes pages: the newly shown panel may not have its
// handle yet, so CanFocus is False; and the LCL restores focus to the clicked
// result list after its OnClick returns, taking it back from us.
//
// So keep asking until the focus has ACTUALLY LANDED -- ActiveControl is the
// only honest test -- and give up loudly after a bounded number of tries rather
// than spinning a timer forever on a page that will never accept focus.
procedure TPrefsForm.ClearSearchHighlight(const aRoot: TWinControl);
var
   i: integer;
begin
   for i := 0 to aRoot.ControlCount - 1 do
      begin
      // Only a row caption: those are the labels (or, on the Station page,
      // static texts -- issue 278) that carry a FocusControl.  Section
      // headings are bold by design and must be left alone, and they have none.
      if CaptionFocusControl(aRoot.Controls[i]) <> nil then
         begin
         aRoot.Controls[i].Font.Style := [];
         aRoot.Controls[i].Font.Color := clDefault;
         end;

      if aRoot.Controls[i] is TWinControl then
         begin
         ClearSearchHighlight(TWinControl(aRoot.Controls[i]));
         end;
      end;
end;

procedure TPrefsForm.HighlightSearchedRow(const aControl: TWinControl);
var
   i: integer;
   lbl: TControl;   (* a TLabel or a TStaticText -- CaptionFocusControl *)
begin
   // Whole form, not just this page: the operator may have searched twice, and
   // the earlier hit can be on a page that is no longer showing.  Walking a
   // LIVE tree also means a regenerated page cannot leave a dangling label
   // reference behind -- which storing "the last one highlighted" would.
   ClearSearchHighlight(Self);

   if (aControl = nil) or (aControl.Parent = nil) then
      begin
      Exit;
      end;

   for i := 0 to aControl.Parent.ControlCount - 1 do
      begin
      lbl := aControl.Parent.Controls[i];
      if CaptionFocusControl(lbl) = aControl then
         begin
         lbl.Font.Style := [fsBold];
         lbl.Font.Color := clHighlight;
         Exit;
         end;
      end;
end;

procedure TPrefsForm.FocusTimerTick(Sender: TObject);
var
   ctl: TWinControl;
   activeName: string;
begin
   ctl := FPendingFocus;

   // Gone: the form closed, or a regenerated page freed the control.  Ordinary.
   if ctl = nil then
      begin
      FFocusTimer.Enabled := False;
      Exit;
      end;

   Inc(FFocusTries);

   // SCROLL FIRST, and on every attempt.  A hit below the fold is barely found
   // -- the generated pages are scroll boxes and a searched setting is often
   // well down one (NY4I, 2026-08-17).  Doing it before the focus attempt also
   // means a row that can never take focus is still brought into view.
   ScrollControlIntoView(ctl);
   HighlightSearchedRow(ctl);

   // A DISPLAY-ONLY ROW WILL NEVER FOCUS, by design -- read-only and ckList /
   // ctFreqList rows are deliberately unbound and disabled.  Scrolling to it is
   // the whole of what we can do, so stop here rather than spending fifteen
   // attempts and then warning about something working as intended.
   if not ctl.Enabled then
      begin
      FFocusTimer.Enabled := False;
      FPendingFocus       := nil;
      logger.Debug('[Prefs] scrolled to %s (read-only, cannot take focus)', [ctl.Name]);
      Exit;
      end;

   if ctl.CanFocus then
      begin
      ctl.SetFocus;
      end;

   // LANDED?  Asking ActiveControl rather than trusting SetFocus is the whole
   // point: SetFocus succeeded on the first attempt too, and focus was then
   // taken straight back.
   if ActiveControl = ctl then
      begin
      FFocusTimer.Enabled := False;
      FPendingFocus       := nil;
      logger.Debug('[Prefs] focus -> %s after %d attempt(s)', [ctl.Name, FFocusTries]);
      Exit;
      end;

   if FFocusTries >= FOCUS_MAX_TRIES then
      begin
      FFocusTimer.Enabled := False;
      FPendingFocus       := nil;
      activeName := '<none>';
      if ActiveControl <> nil then
         begin
         activeName := ActiveControl.Name;
         end;
      // NOT silent.  A setting the operator searched for and cannot type into
      // is exactly the failure this whole mechanism exists to prevent.
      logger.Warn('[Prefs] gave up focusing %s after %d attempts ' +
                  '(canfocus=%s, active=%s)',
                  [ctl.Name, FFocusTries,
                   BoolToStr(ctl.CanFocus, True),
                   activeName]);
      end;
end;

// Maps a legacy Ctrl-J command spelling to the control that edits it.
//
// TWO SOURCES, DELIBERATELY, because the form genuinely has two kinds of field
// and neither alone would cover 'MY GRID':
//
//   1. The hand-wired Station panel (StationFields), which calls
//      ApplyAndStoreCommand directly and is NOT in the settings registry --
//      BuildSearchIndex says so itself, and that is exactly why Preferences
//      search cannot find MY GRID today.
//   2. FSearchIndex, covering every registry-bound setting.
//
// Returns nil when the command is on no panel -- an honest "I cannot take you
// there", which the caller turns into a fallback rather than a wrong guess.
function TPrefsForm.ControlForCommand(const aCommand: string): TWinControl;
var
   f: TStationField;
   i: integer;
begin
   Result := nil;

   for f in StationFields do
      begin
      if SameText(f.Command, aCommand) then
         begin
         Result := f.Edit;
         Exit;
         end;
      end;

   if not FSearchIndexBuilt then
      begin
      BuildSearchIndex;
      end;

   for i := Low(FSearchIndex) to High(FSearchIndex) do
      begin
      if SameText(FSearchIndex[i].Command, aCommand) then
         begin
         Result := FSearchIndex[i].Control;
         Exit;
         end;
      end;
end;

procedure TPrefsForm.ActivateSearchHit(const aIndex: integer);
var
   e: TPrefsSearchEntry;
begin
   if (aIndex < 0) or (aIndex > High(FSearchHits)) then
      begin
      Exit;
      end;

   e := FSearchIndex[FSearchHits[aIndex].Entry];
   HideSearchResults;

   FocusControlOnItsSection(e.Control);

   logger.Debug('[Prefs] search -> %s (%s), section tag=%d',
                [e.Caption, e.Command, e.SectionTag]);
end;

procedure TPrefsForm.edtSearchChange(Sender: TObject);
begin
   RunSearch(edtSearch.Text);
end;

procedure TPrefsForm.edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
   page: integer;
begin
   // FOCUS NEVER LEAVES THE BOX. The keys below move the grid's Row WITHOUT
   // focusing it, so the operator keeps typing, narrowing and choosing without
   // reaching for the mouse. Focusing the grid instead would stop the next
   // keystroke reaching the edit, which is the whole point of the pattern.
   if (FSearchPanel = nil) or (FSearchGrid = nil) then
      begin
      Exit;
      end;

   (* DOWN REOPENS THE LIST for the text already in the box -- after a hit
     was chosen, after Escape, or after focus went away and came back. *)
   if not FSearchPanel.Visible then
      begin
      if (Key = VK_DOWN) and (Trim(string(edtSearch.Text)) <> '') then
         begin
         RunSearch(string(edtSearch.Text));
         Key := 0;
         end;
      Exit;
      end;

   if Key = VK_ESCAPE then
      begin
      HideSearchResults;
      Key := 0;
      Exit;
      end;

   (* No row to move or choose ("No setting matches"): every other key is the
     box's own -- Home and End move the caret. *)
   if FSearchGrid.RowCount = 0 then
      begin
      Exit;
      end;

   page := Max(1, FSearchFitRows - 1);
   case Key of
      VK_DOWN:
         begin
         MoveSearchRow(1);
         Key := 0;
         end;

      VK_UP:
         begin
         MoveSearchRow(-1);
         Key := 0;
         end;

      VK_NEXT:
         begin
         MoveSearchRow(page);
         Key := 0;
         end;

      VK_PRIOR:
         begin
         MoveSearchRow(-page);
         Key := 0;
         end;

      (* Home and End go to the list's ends while it is open, as in a combo
        box's drop-down; with Shift they stay the box's (select to an end). *)
      VK_HOME:
         begin
         if Shift = [] then
            begin
            MoveSearchRow(-FSearchGrid.RowCount);
            Key := 0;
            end;
         end;

      VK_END:
         begin
         if Shift = [] then
            begin
            MoveSearchRow(FSearchGrid.RowCount);
            Key := 0;
            end;
         end;

      VK_RETURN:
         begin
         ActivateSearchHit(FSearchGrid.Row);
         Key := 0;
         end;
   end;
end;

procedure TPrefsForm.edtSearchExit(Sender: TObject);
begin
   (* The grid is csNoFocus, so a click on a row should not get here; a click
     on the tree, a page's input, or Tab does, and the list closes. Should a
     widget set focus the grid anyway, the list stays for the click to choose
     a row: by OnExit the form's ActiveControl is already the new control
     (TCustomForm.SetFocusedControl sets it before CM_EXIT). *)
   if ActiveControl = FSearchGrid then
      begin
      Exit;
      end;
   HideSearchResults;
end;

procedure TPrefsForm.SearchGridExit(Sender: TObject);
begin
   (* Focus left a grid that took it after all: the list closes unless the
     focus went back to the box. *)
   if ActiveControl <> edtSearch then
      begin
      HideSearchResults;
      end;
end;

procedure TPrefsForm.SearchGridMouseUp(Sender: TObject; Button: TMouseButton;
                                       Shift: TShiftState; X, Y: integer);
var
   col, row: Longint;
begin
   if Button <> mbLeft then
      begin
      Exit;
      end;
   (* Inside the cells only: a release over the scroll bar is not a choice. *)
   if (X < 0) or (Y < 0) or
      (X >= FSearchGrid.ClientWidth) or (Y >= FSearchGrid.ClientHeight) then
      begin
      Exit;
      end;
   FSearchGrid.MouseToCell(X, Y, col, row);
   if (row >= 0) and (row < FSearchGrid.RowCount) then
      begin
      ActivateSearchHit(row);
      end;
end;

procedure TPrefsForm.SearchGridPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                             aState: TGridDrawState);
begin
   (* THE WHERE COLUMN IS GREYED, context without competing with the setting
     itself -- except on the selected row, where the grid's own highlight
     text colour stays (clGrayText on clHighlight is unreadable). System
     colours, so a dark or high-contrast theme still reads. *)
   if (aCol = SEARCH_COL_WHERE) and not (gdSelected in aState) then
      begin
      FSearchGrid.Canvas.Font.Color := QuietText;
      end;
end;

procedure TPrefsForm.SearchPageMouseDown(Sender: TObject; Button: TMouseButton;
                                         Shift: TShiftState; X, Y: integer);
begin
   HideSearchResults;
end;

procedure TPrefsForm.tvNavMouseDown(Sender: TObject; Button: TMouseButton;
                                    Shift: TShiftState; X, Y: integer);
var
   node: TTreeNode;
begin
   (* A click on the tree closes the search list (as a click on a page does). *)
   HideSearchResults;

   if Button <> mbLeft then
      begin
      Exit;
      end;

   // THE EXPAND SIGN IS NOT OURS TO HANDLE.  The tree already toggles on a
   // click there; toggling again here would undo it and the chevron would look
   // dead.  htOnButton is that hit and nothing else.
   if htOnButton in tvNav.GetHitTestInfoAt(X, Y) then
      begin
      Exit;
      end;

   node := tvNav.GetNodeAt(X, Y);
   if (node = nil) or (not node.HasChildren) then
      begin
      Exit;
      end;

   // A DIFFERENT row: let the selection change, and tvNavChange opens it. Only
   // a re-click on the row that is ALREADY selected toggles, which is what
   // makes this additive rather than a second, competing expand rule.
   if node <> tvNav.Selected then
      begin
      Exit;
      end;

   if node.Expanded then
      begin
      node.Collapse(False);
      end
   else
      begin
      node.Expand(False);
      end;
end;
procedure TPrefsForm.tvNavExpanded(Sender: TObject; Node: TTreeNode);
var
   i: integer;
   sibling: TTreeNode;
begin
   // ONE BRANCH OPEN AT A TIME, so the strip needs a scrollbar as rarely as
   // possible.
   //
   // The arithmetic, because this is a constraint rather than a preference
   // (NY4I: "I don't want to scroll that vertical left pane"). RECOUNTED
   // 2026-08-18 -- the numbers that were here had gone stale as sections were
   // added, and they overstated the headroom:
   //
   //   pane 541px at 26px/row      = 20 rows visible
   //   top-level sections          = 18   (this comment used to say 16)
   //   every row with all open     = 30   (this comment used to say 27)
   //
   //   collapsed              18 rows   fits, two spare (not four)
   //   Hardware open          20 rows   fits exactly, none spare
   //   CW Settings open       19 rows   fits
   //   External Software open 22 rows   SCROLLS
   //   Operating open         23 rows   SCROLLS
   //
   // SO THE NO-SCROLL PROMISE IS ALREADY NOT BEING KEPT for the two largest
   // branches, and it stopped being kept silently. ssAutoVertical means it
   // degrades rather than clips, which is why nobody noticed.
   //
   // LEFT AS IS ON PURPOSE (NY4I, 2026-08-18): "leave it for now. I have seen
   // places to rearrange some of the items (like more CW Settings under
   // hardware but that is an example). So once I rearrange, we can review this
   // again." Rearranging the sections changes the counts, so tuning the rule
   // before that would be tuning against numbers about to move.
   //
   // Collapsing the siblings keeps the worst case at 18 + the largest branch.
   //
   // Worth knowing when that review happens: this rule is ALSO why Hardware
   // appears collapsed after visiting another section. Preferences selects
   // Hardware on open and tvNavChange expands it, so the first sight of the
   // window shows its children -- but navigating to any other branch collapses
   // it, and coming back from a modal does not re-run the initial selection.
   // NY4I read that as a regression on 2026-08-18; it is this rule working.
   if (Node = nil) or (Node.Parent <> nil) then
      begin
      Exit;
      end;

   for i := 0 to tvNav.Items.TopLvlCount - 1 do
      begin
      sibling := tvNav.Items.TopLvlItems[i];
      if (sibling <> Node) and sibling.Expanded then
         begin
         sibling.Collapse(False);
         end;
      end;
end;

procedure TPrefsForm.tvNavChange(Sender: TObject);
var
   i: integer;
   wanted: NativeInt;
   shown: boolean;
   panel: TControl;
begin
   // Guarded because this is wired in the resource: streaming can activate a
   // selection before the panels it switches have themselves been read in.
   if (layRadios = nil) or (lblPlaceholder = nil) then
      begin
      Exit;
      end;

   // Identified by TAG, not by caption.  The previous version compared the
   // item's TagString against TC_PREFS_HARDWARE -- the caption constant -- so
   // translating the nav would have stopped section switching from working, and
   // the coupling was invisible.  A Tag survives translation, and being
   // published it can be set in the Object Inspector on a section added there.
   // Selected, not an index: on a tree the selection can be a CHILD, and there
   // is no single index that addresses both levels.
   wanted := NAV_NONE;
   if tvNav.Selected <> nil then
      begin
      wanted := NavTagOf(tvNav.Selected);
      end;
   if wanted <> NAV_ROTATORS then
      begin
      CancelRotatorFind;
      end;
   // The rotators may have been added or renamed on their own page since this
   // one was last shown, so its "Turned by" list is rebuilt from the store.
   if wanted = NAV_ANTENNAS then
      begin
      ShowSelectedAntenna;
      end;

   // A SECTION PANEL IS ANY CHILD OF layContent WHOSE TAG MATCHES.  No case
   // statement and no tag-to-panel table: adding a section is designer work
   // only -- drop a layout in layContent, give it the same Tag as its nav item,
   // and it appears.  Nothing here needs to know the section exists.
   //
   // Tag 0 is skipped, which is what keeps the placeholder (and any future
   // untagged decoration) out of the rotation.  See the NAV_ constants.
   shown := False;
   for i := 0 to layContent.ControlCount - 1 do
      begin
      if layContent.Controls[i] is TControl then
         begin
         panel := layContent.Controls[i];
         if panel.Tag <> NAV_NONE then
            begin
            panel.Visible := (panel.Tag = wanted);
            shown := shown or panel.Visible;
            end;
         end;
      end;

   // A PARENT OPENS ITSELF (NY4I, 2026-08-16).
   //
   // External Software has no panel -- it is a grouping, and its settings live
   // on WSJT-X, External Logger, DXLab and MMTTY beneath it. But the tree opens
   // collapsed, so selecting it showed a bare placeholder reading "this section
   // has not been migrated yet" over four pages that HAVE been migrated. It
   // read as missing functionality; it was a closed node.
   //
   // Expanding on selection makes the children visible at the moment the
   // operator asks about them. tvNavExpanded still collapses the siblings, so
   // the one-branch-at-a-time rule (and the no-scrollbar constraint behind it)
   // is untouched.
   if (tvNav.Selected <> nil) and (tvNav.Selected.HasChildren) and
      (not tvNav.Selected.Expanded) then
      begin
      tvNav.Selected.Expand(False);
      end;

   // The placeholder is the answer for every section that has no panel yet --
   // which is most of them, deliberately: the nav says what this window is
   // GOING to be, so nobody has to guess whether Preferences is meant to grow.
   //
   // Two DIFFERENT states, and saying the wrong one is worse than saying
   // nothing: a grouping node has no panel because its pages are its children,
   // not because nobody has written it.
   if (not shown) and (tvNav.Selected <> nil) and (tvNav.Selected.HasChildren) then
      begin
      lblPlaceholder.Caption :=
         'Choose one of the pages listed under this heading.';
      (* AND LIST THEM (NY4I): the sentence alone on a blank page read as
        something missing.  Built from the node's own children, so a new
        leaf appears here with no table to update. *)
      ShowParentOverview(tvNav.Selected);
      end
   else
      begin
      (* A LEAF WITH NO PANEL (issue 279). It used to say "Use the existing
        configuration screens for it", which named no screen; the one leaf
        that lands here, Web Server, has no settings anywhere. *)
      lblPlaceholder.Caption := UTF8Encode(SPrefsPageHasNoSettingsYet);
      if FParentOverview <> nil then
         begin
         FParentOverview.Visible := False;
         end;
      end;
   lblPlaceholder.Visible := not shown;

   // SAY WHICH SECTION OPENED AND WHETHER IT HAD ANYTHING TO SHOW.  Nothing
   // outside the process can determine this: an LCL TLabel is a TGraphicControl
   // with no window handle, so a placeholder-only section is indistinguishable
   // from an empty one to any window-enumerating harness -- which is precisely
   // how the nav tree itself stayed empty for a whole session without a single
   // line in the log.  One Debug line per section click makes the sweep in
   // test/ui/Test-PreferencesSections.ps1 assert on the form's OWN answer than
   // inferring one from the outside.
   if shown then
      begin
      logger.Debug('[Prefs] section tag=%d -> panel', [wanted]);
      end
   else
      begin
      logger.Debug('[Prefs] section tag=%d -> placeholder', [wanted]);
      end;

   // The cluster directory is NOT built here.  Opening the section was already
   // far better than building it on every refresh -- 1864 ms measured, once --
   // but a section that pauses when you click it still reads as a slow program.
   // It is built from the drop-down instead; see cbxClusterServerPopup.
end;

(* A PANEL-LESS HEADING'S OVERVIEW: one button per child page, captioned with
  the child's nav text (already translated) and carrying its Tag, under the
  placeholder sentence.  Read from the tree every time, never from a table.

  The previous links are HIDDEN AND RELEASED, not freed: this runs from
  tvNavChange, which a link's own OnClick reaches through SelectPage, and
  freeing the button whose click is still being handled would free it under
  its own handler.  Application.ReleaseComponent frees it once that returns. *)
procedure TPrefsForm.ShowParentOverview(const aNode: TTreeNode);
const
   LINK_MIN_W   = 160;
   LINK_CHROME  = 24;
   LINK_H       = 26;
   LINK_GAP     = 6;
var
   child: TTreeNode;
   link: TPrefsOverviewLink;
   i, y: integer;
begin
   if FParentOverview = nil then
      begin
      FParentOverview := TPanel.Create(Self);
      FParentOverview.Parent      := layContent;
      FParentOverview.Tag         := NAV_NONE;   // never a section panel
      FParentOverview.BevelOuter  := bvNone;
      FParentOverview.ParentColor := True;
      FParentOverview.Caption     := '';
      end;

   for i := FParentOverview.ControlCount - 1 downto 0 do
      begin
      if FParentOverview.Controls[i] is TPrefsOverviewLink then
         begin
         FParentOverview.Controls[i].Visible := False;
         Application.ReleaseComponent(FParentOverview.Controls[i]);
         end;
      end;

   FParentOverview.SetBounds(lblPlaceholder.Left,
                             lblPlaceholder.Top + lblPlaceholder.Height + 8,
                             lblPlaceholder.Width, LINK_H);
   y := 0;
   child := aNode.GetFirstChild;
   while child <> nil do
      begin
      link := TPrefsOverviewLink.Create(FParentOverview);
      link.Parent  := FParentOverview;
      link.Caption := LclText(child.Text);
      link.PageTag := NavTagOf(child);
      link.OnClick := OverviewLinkClick;
      link.SetBounds(0, y,
                     Max(LINK_MIN_W, TextWidthInFont(link.Font, link.Caption) + LINK_CHROME),
                     LINK_H);
      Inc(y, LINK_H + LINK_GAP);
      child := child.GetNextSibling;
      end;

   FParentOverview.Height  := Max(LINK_H, y);
   FParentOverview.Visible := True;
end;

(* A link opens its page THROUGH THE TREE (SelectPage), so the nav selection
  and the page shown cannot disagree. *)
procedure TPrefsForm.OverviewLinkClick(Sender: TObject);
begin
   if Sender is TPrefsOverviewLink then
      begin
      SelectPage(TPrefsOverviewLink(Sender).PageTag);
      end;
end;

function TPrefsForm.DescribeRadioAddress(const aAddress: string): string;
begin
   Result := SavedRadiosAtAddress(FStore, aAddress, DisplayNameId);
end;

procedure TPrefsForm.btnAddClick(Sender: TObject);
begin
   if not ReleaseShowingEditor(FEditor) then
      begin
      Exit;
      end;
   if FEditor = nil then
      begin
      FEditor := TRadioEditForm.Create(Self);
      KeepAbovePreferences(FEditor);
      FEditor.OnDescribeAddress := DescribeRadioAddress;
      end;

   FEditIsNew  := True;
   FEditTarget := nil;
   FreeAndNil(FEditClone);
   FEditClone := TRadioDefinition.Create;
   FEditClone.Name := FStore.UniqueRadioName(SDefaultRadioName);

   FEditor.EditRadio(FEditClone, EditorDone);
end;

procedure TPrefsForm.btnEditClick(Sender: TObject);
begin
   EditSelectedRadio;
end;

procedure TPrefsForm.EditSelectedRadio;
var
   radio: TRadioDefinition;
begin
   if not ReleaseShowingEditor(FEditor) then
      begin
      Exit;
      end;
   radio := SelectedRadio;
   if radio = nil then
      begin
      Exit;
      end;

   if FEditor = nil then
      begin
      FEditor := TRadioEditForm.Create(Self);
      KeepAbovePreferences(FEditor);
      FEditor.OnDescribeAddress := DescribeRadioAddress;
      end;

   // The editor works on a CLONE, so Cancel really cancels.  The original is
   // remembered so the result can be copied back onto it -- keeping the object
   // identity means profiles referring to it stay valid.
   FEditIsNew  := False;
   FEditTarget := radio;
   FreeAndNil(FEditClone);
   FEditClone := radio.Clone;

   FEditor.EditRadio(FEditClone, EditorDone);
end;

procedure TPrefsForm.EditRadioInSlot(aSlot: integer);
var
   radio: TRadioDefinition;
begin
   if FStore.ActiveProfile = nil then
      begin
      Exit;
      end;
   radio := FStore.FindRadioById(FStore.ActiveProfile.RadioIdForSlot(aSlot));
   if radio = nil then
      begin
      logger.Info('[Prefs] the active profile has no radio in slot %d', [aSlot]);
      Exit;
      end;
   FSelectRadioName := radio.Name;
   RefreshRadioList;
   EditSelectedRadio;
end;

procedure TPrefsForm.lstRadiosDblClick(Sender: TObject);
begin
   EditSelectedRadio;
end;

procedure TPrefsForm.btnDuplicateClick(Sender: TObject);
var
   radio, copy: TRadioDefinition;
   err: string;
begin
   radio := SelectedRadio;
   if radio = nil then
      begin
      Exit;
      end;

   copy := FStore.DuplicateRadio(radio, err);
   if copy <> nil then
      begin
      Dirty := True;
      RefreshLibraries;
      end
   else
      begin
      ShowMessage(err);
      end;
end;

procedure TPrefsForm.btnRemoveClick(Sender: TObject);
var
   radio: TRadioDefinition;
   err: string;
begin
   radio := SelectedRadio;
   if radio = nil then
      begin
      Exit;
      end;

   (* AN LCL FORM WAS ASKING FOR ITS OWN NATIVE HANDLE so that a Win32 message
     box could be owned by it -- Self.Handle, PAnsiChar, WinAnsi and all. A
     QuestionDlg is application-modal and the LCL owns the ownership.

     Yes stays the default: MB_YESNO with no MB_DEFBUTTON2 focused the first
     button, and QuestionDlg's 'IsDefault' marker applies to the button BEFORE
     it, so it goes after mrYes. *)
   if QuestionDlg('TR4W', LclText(Format(TC_PREFS_CONFIRMREMOVE, [radio.Name])),
                  mtConfirmation, [mrYes, 'IsDefault', mrNo], 0) <> mrYes then
      begin
      Exit;
      end;

   // The store refuses while a profile still refers to it, and says which --
   // a dangling reference would be a profile that silently loses a radio.
   if FStore.DeleteRadio(radio.Name, err) then
      begin
      Dirty := True;
      RefreshLibraries;
      end
   else
      begin
      ShowMessage(err);
      end;
end;

procedure TPrefsForm.EditorDone(const aAccepted: boolean);
var
   err: string;
begin
   if not aAccepted then
      begin
      FreeAndNil(FEditClone);
      Exit;
      end;

   if FEditIsNew then
      begin
      if FStore.AddRadio(FEditClone, err) then
         begin
         (* The new radio's row is wherever its name sorts; select it there. *)
         FSelectRadioName := FEditClone.Name;
         FEditClone := nil;   // the store owns it now
         end
      else
         begin
         ShowMessage(err);
         FreeAndNil(FEditClone);
         end;
      end
   else if FEditTarget <> nil then
      begin
      // A rename has to go through the store so profile references follow it.
      if not SameText(FEditTarget.Name, FEditClone.Name) then
         begin
         if not FStore.RenameRadio(FEditTarget.Name, FEditClone.Name, err) then
            begin
            ShowMessage(err);
            FreeAndNil(FEditClone);
            Exit;
            end;
         end;
      FEditTarget.Assign(FEditClone);
      (* A rename moves the row; the old name is no longer a tag. *)
      FSelectRadioName := FEditTarget.Name;
      FreeAndNil(FEditClone);
      end;

   Dirty := True;
   RefreshLibraries;
end;

procedure TPrefsForm.btnNewProfileClick(Sender: TObject);
var
   prof: TStationProfile;
   name: string;
   err: string;
begin
   name := '';
   if not AskForText(TC_PREFS_PROFILES, TC_PREFS_NEWPROFILE, name) then
      begin
      Exit;
      end;

   prof := TStationProfile.Create;
   prof.Name := name;
   (* As the station works now, or is about to when this is saved. *)
   prof.TwoRadioMode := chkTwoRadioMode.Checked;
   if FStore.AddProfile(prof, err) then
      begin
      Dirty := True;
      { One refill: combo, selection and fields together, so nothing between
        them can be mistaken for the operator editing a profile. }
      BeginLoading;
      try
         RefreshProfileCombo;
         SelectByTag(cbxProfile, prof.Name);
         if logger.IsDebugEnabled then
            begin
            logger.Debug('[Prefs] new profile "%s" (len %d): %d item(s) ' +
                         '-> ItemIndex=%d, SelectedTag="%s", HasTag=%s',
                         [prof.Name, Length(prof.Name), cbxProfile.Items.Count,
                          cbxProfile.ItemIndex, SelectedTag(cbxProfile),
                          BoolToStr(HasTag(cbxProfile, prof.Name), True)]);
            end;
      finally
         EndLoading;
      end;
      RefreshProfileFields;
      end
   else
      begin
      prof.Free;
      ShowMessage(err);
      end;
end;

procedure TPrefsForm.btnRenameProfileClick(Sender: TObject);
var
   prof: TStationProfile;
   name: string;
begin
   prof := CurrentProfile;
   if prof = nil then
      begin
      Exit;
      end;

   name := prof.Name;
   if not AskForText(TC_PREFS_PROFILES, TC_PREFS_RENAMEPROFILE, name) then
      begin
      Exit;
      end;
   if Trim(name) = '' then
      begin
      Exit;
      end;

   if FStore.ActiveProfileName = prof.Name then
      begin
      FStore.ActiveProfileName := Trim(name);
      end;
   prof.Name := Trim(name);
   Dirty := True;
   BeginLoading;
   try
      RefreshProfileCombo;
      SelectByTag(cbxProfile, prof.Name);
   finally
      EndLoading;
   end;
   RefreshProfileFields;
end;

procedure TPrefsForm.btnDeleteProfileClick(Sender: TObject);
var
   prof: TStationProfile;
   err: string;
begin
   prof := CurrentProfile;
   if prof = nil then
      begin
      Exit;
      end;
   if FStore.DeleteProfile(prof.Name, err) then
      begin
      Dirty := True;
      RefreshLibraries;
      end
   else
      begin
      ShowMessage(err);
      end;
end;

procedure TPrefsForm.cbxProfileChange(Sender: TObject);
begin
   if Loading then
      begin
      Exit;
      end;
   RefreshProfileFields;
end;

// Six controls, six handlers, one line each.  They used to share one
// HandleFieldChange; it never looked at Sender, so sharing was SAFE -- but it
// was one control's handler wearing six controls' hats, and the Object
// Inspector gave no hint that retyping it on one would change all six.
procedure TPrefsForm.cbxCW1Change(Sender: TObject);
begin
   CaptureProfileFields;
end;

procedure TPrefsForm.cbxCW2Change(Sender: TObject);
begin
   CaptureProfileFields;
end;

procedure TPrefsForm.chkSpeedSync1Change(Sender: TObject);
begin
   CaptureProfileFields;
end;

procedure TPrefsForm.chkSpeedSync2Change(Sender: TObject);
begin
   CaptureProfileFields;
end;

procedure TPrefsForm.chkSO2RChange(Sender: TObject);
begin
   CaptureProfileFields;
   if (not Loading)                                  and
      (FStore.ActiveProfile <> nil)                  and
      (CurrentProfile = FStore.ActiveProfile)        then
      begin
      ShowTwoRadioModeInBothBoxes(chkSO2R.Checked);
      end;
end;

procedure TPrefsForm.chkAutoConnectChange(Sender: TObject);
begin
   CaptureProfileFields;
end;

(* A DESIGNED HANDLER OWNS ITS OWN Dirty: HookDirtyMarker leaves a control
  that already has an OnChange alone, so without the MarkDirty an edit to the
  URL would no longer arm Save. MarkDirty ignores the loading pass itself. *)
procedure TPrefsForm.edtHamScoreURLChange(Sender: TObject);
begin
   ShowHamScorePlainHttpNote;
   MarkDirty(Sender);
end;

procedure TPrefsForm.chkHamScoreVerifyChange(Sender: TObject);
begin
   ShowHamScorePlainHttpNote;
   MarkDirty(Sender);
end;

procedure TPrefsForm.edtScorePostURLChange(Sender: TObject);
begin
   ShowScoreVerifyNote;
   MarkDirty(Sender);
end;

procedure TPrefsForm.chkScoreVerifyChange(Sender: TObject);
begin
   ShowScoreVerifyNote;
   MarkDirty(Sender);
end;

(* THE NOTE UNDER THE HAMSCORE URL: one label, two mutually exclusive messages.

  - the URL is http://: the plain-http note (the password is unencrypted), and
    the certificate box is DISABLED -- a plain connection has no certificate,
    so the choice is ignored, and the box keeps its saved value;
  - the URL is https:// and the certificate box is CLEARED: the unverified
    warning (issue 256);
  - otherwise hidden.

  Asked on every keystroke and after the page loads, and it only sets Visible,
  Enabled and Caption -- it blocks nothing and marks nothing changed.

  NIL-SAFE ON PURPOSE. Streaming the .lfm fires the edit's OnChange, and the
  label is streamed AFTER the edit, so on that first call the field is still
  nil. LoadStore calls this again once every value is in place. *)
procedure TPrefsForm.ShowHamScorePlainHttpNote;
var
   plain: boolean;
begin
   if (lblHamScoreHttpNote = nil) or
      (edtHamScoreURL = nil)      or
      (chkHamScoreVerify = nil)   then
      begin
      Exit;
      end;
   plain := IsPlainHttpUrl(edtHamScoreURL.Text);
   chkHamScoreVerify.Enabled := not plain;
   if plain then
      begin
      lblHamScoreHttpNote.Caption := UTF8Encode(SHamScorePlainHttpNote);
      lblHamScoreHttpNote.Visible := True;
      end
   else if not chkHamScoreVerify.Checked then
      begin
      lblHamScoreHttpNote.Caption := UTF8Encode(SVerifyServerOffWarning);
      lblHamScoreHttpNote.Visible := True;
      end
   else
      begin
      lblHamScoreHttpNote.Visible := False;
      end;
end;

(* THE SCORE BOARD'S CERTIFICATE BOX (issue 256). It governs the Posting URL, so
  a plain http:// Posting URL disables it (nothing to verify; the saved value
  is kept) and hides the warning; an https:// one shows the warning while the
  box is cleared. Nil-safe for the same streaming reason as above. *)
procedure TPrefsForm.ShowScoreVerifyNote;
var
   plain: boolean;
begin
   if (lblScoreVerifyNote = nil) or
      (edtScorePostURL = nil)    or
      (chkScoreVerify = nil)     then
      begin
      Exit;
      end;
   plain := IsPlainHttpUrl(edtScorePostURL.Text);
   chkScoreVerify.Enabled := not plain;
   lblScoreVerifyNote.Visible := (not plain) and (not chkScoreVerify.Checked);
end;


procedure TPrefsForm.chkTCIServerChange(Sender: TObject);
begin
   CaptureProfileFields;
end;


{ --------------------------------------------------------------- Logging --- }


{ ------------------------------------------------------------ TCI Server --- }


{ ------------------------------------------------------------- chevrons ---- }

// ApplyChevronToItem WAS HERE AND IS NOT PORTED.  It was 86 lines of
// hand-restyling: FMX's Win10Modern style draws a TTreeNode expander as
// two filled 7x7 triangles, where Windows Explorer -- and everyone's
// expectation of a tree -- uses a stroked chevron, so the routine walked each
// item's children, found the TPath objects and rewrote their Data, Fill and
// Stroke.
//
// The LCL's TTreeView is the native Windows control and draws Explorer's
// expander itself.  The defect being worked around does not exist here, so
// the workaround does not come with us.  This is the FIRST thing the port has
// deleted rather than translated, and it will not be the last: some of what
// these forms do is compensation for FMX, not behaviour TR4W wants.

procedure TPrefsForm.NoteRadiosNavItem(item: TTreeNode);
begin
   // FIRST match wins, so a later item with the same tag cannot displace it.
   if (FNavWanted = nil) and (NavTagOf(item) = NAV_RADIOS) then
      begin
      FNavWanted := item;
      end;
end;

procedure TPrefsForm.BuildNavTree;
begin
   // BUILT IN CODE, not streamed.  An LCL TTreeNode is not a component, so
   // unlike FMX the 27 items cannot live in the form resource.  Tags are
   // reproduced EXACTLY as the designer had them -- the panel dispatch keys
   // off Tag and Lint-FormTags gates it, so renumbering would silently point
   // every menu entry at the wrong page.

   // INSTALLED HERE, not left to the caller.  Every line below hard-casts a
   // TTreeNode to TNavNode to set Tag, which is only true because the node
   // class hook makes the tree produce TNavNodes.  Without it those casts
   // write an integer past the end of a plain TTreeNode -- silent heap
   // corruption, no exception, and nothing the compiler can see.  Putting the
   // install in the same routine as the casts makes the ordering an invariant
   // of the code rather than a rule someone has to remember.
   UseNavNodes(tvNav);

   tvNav.Items.BeginUpdate;
   try
      tvNav.Items.Clear;

      navStation := tvNav.Items.Add(nil, SPrefsNavStation);
      TNavNode(navStation).Tag := 1;
      navHardware := tvNav.Items.Add(nil, SPrefsNavHardware);
      TNavNode(navHardware).Tag := 2;
      navRadios := tvNav.Items.AddChild(navHardware, SPrefsNavRadios);
      TNavNode(navRadios).Tag := 26;
      navRotators := tvNav.Items.AddChild(navHardware, SPrefsNavRotators);
      TNavNode(navRotators).Tag := 27;
      navAntennas := tvNav.Items.AddChild(navHardware, SPrefsNavAntennas);
      TNavNode(navAntennas).Tag := NAV_ANTENNAS;
      navKeyers := tvNav.Items.AddChild(navHardware, SPrefsNavCWKeyers);
      TNavNode(navKeyers).Tag := NAV_KEYERS;
      navSO2RBox := tvNav.Items.AddChild(navHardware, SPrefsNavSO2RBox);
      TNavNode(navSO2RBox).Tag := NAV_SO2RBOX;
      navCluster := tvNav.Items.Add(nil, SPrefsNavDXCluster);
      TNavNode(navCluster).Tag := 3;
      navClusterSpots := tvNav.Items.AddChild(navCluster, SPrefsNavClusterSpots);
      TNavNode(navClusterSpots).Tag := NAV_CLUSTERSPOTS;
      navSpecialCalls := tvNav.Items.AddChild(navCluster, SSpecialCallsHeading);
      TNavNode(navSpecialCalls).Tag := NAV_SPECIALCALLS;
      navOperating := tvNav.Items.Add(nil, SPrefsNavOperating);
      TNavNode(navOperating).Tag := 21;
      navBandMap := tvNav.Items.AddChild(navOperating, SPrefsNavBandMap);
      TNavNode(navBandMap).Tag := 20;
      navBandMapWindow := tvNav.Items.AddChild(navBandMap, SPrefsNavBandMapWindow);
      TNavNode(navBandMapWindow).Tag := NAV_BANDMAPWINDOW;
      navBands := tvNav.Items.AddChild(navOperating, SPrefsNavBands);
      TNavNode(navBands).Tag := 24;
      // Issue 235: what is sent around your own call (DE ENABLE).
      navEntry := tvNav.Items.AddChild(navOperating, SPrefsNavEntryAndDupeChecking);
      TNavNode(navEntry).Tag := NAV_ENTRY;
      navMessages := tvNav.Items.AddChild(navOperating, SPrefsNavMessages);
      TNavNode(navMessages).Tag := NAV_MESSAGES;
      navOnlineScoring := tvNav.Items.AddChild(navOperating, SPrefsNavOnlineScoring);
      TNavNode(navOnlineScoring).Tag := 22;
      navTwoRadio := tvNav.Items.AddChild(navOperating, SPrefsNavTwoRadioMode);
      TNavNode(navTwoRadio).Tag := 25;
      navSCP := tvNav.Items.Add(nil, 'SCP');
      TNavNode(navSCP).Tag := 4;
      navUDPBroadcast := tvNav.Items.Add(nil, SPrefsNavUDPBroadcast);
      TNavNode(navUDPBroadcast).Tag := 5;
      navNetwork := tvNav.Items.Add(nil, SPrefsNavNetwork);
      TNavNode(navNetwork).Tag := 6;
      navAppearance := tvNav.Items.Add(nil, SPrefsNavAppearance);
      TNavNode(navAppearance).Tag := 7;
      // Under Appearance, because that is where an operator looks for it, and
      // as its own page because fifty elements x two drop-downs will not fit
      // on the designed panel.
      navColors := tvNav.Items.AddChild(navAppearance, SPrefsNavColors);
      TNavNode(navColors).Tag := NAV_COLORS;
      navLogDisplay := tvNav.Items.AddChild(navAppearance, SPrefsNavLogDisplay);
      TNavNode(navLogDisplay).Tag := NAV_LOGDISPLAY;
      navLogging := tvNav.Items.Add(nil, SPrefsNavLogging);
      TNavNode(navLogging).Tag := 8;
      navBackup := tvNav.Items.Add(nil, SPrefsNavBackup);
      TNavNode(navBackup).Tag := 9;
      navContest := tvNav.Items.Add(nil, SPrefsNavContest);
      TNavNode(navContest).Tag := 10;
      (* THE CONTEST LEAVES, split off the Contest page by topic (NY4I).
        Their placements are in DeclarePrefsPlacements. *)
      navContestQSO := tvNav.Items.AddChild(navContest, SPrefsNavQSOSettings);
      TNavNode(navContestQSO).Tag := NAV_CONTESTQSO;
      navContestModes := tvNav.Items.AddChild(navContest, SPrefsGroupModes);
      TNavNode(navContestModes).Tag := NAV_CONTESTMODES;
      navContestInitialEx := tvNav.Items.AddChild(navContest, SPrefsGroupInitialExchange);
      TNavNode(navContestInitialEx).Tag := NAV_CONTESTINITIALEX;
      navContestMults := tvNav.Items.AddChild(navContest, SPrefsGroupMultiplierData);
      TNavNode(navContestMults).Tag := NAV_CONTESTMULTS;
      navContestQuickQSL := tvNav.Items.AddChild(navContest, SPrefsNavQuickQSL);
      TNavNode(navContestQuickQSL).Tag := NAV_CONTESTQUICKQSL;
      navContestQTC := tvNav.Items.AddChild(navContest, SPrefsNavQTC);
      TNavNode(navContestQTC).Tag := NAV_CONTESTQTC;
      navContestRules := tvNav.Items.AddChild(navContest, SPrefsNavContestRules);
      TNavNode(navContestRules).Tag := NAV_CONTESTRULES;
      navContestCabrillo := tvNav.Items.AddChild(navContest, SPrefsNavCabrilloHeadings);
      TNavNode(navContestCabrillo).Tag := NAV_CONTESTCABRILLO;
      // Issue 235: LOG SUB TITLE and CONTACTS PER PAGE -- the printed log.
      navPrintedLog := tvNav.Items.AddChild(navContest, SPrefsNavPrintedLog);
      TNavNode(navPrintedLog).Tag := NAV_PRINTEDLOG;
      (* Issue 235: the country file and what is done with calls it cannot
        place.  Where "More settings" was, which emptied and went. *)
      navFiles := tvNav.Items.Add(nil, SPrefsNavFilesAndUpdates);
      TNavNode(navFiles).Tag := NAV_FILES;
      navAudio := tvNav.Items.Add(nil, SPrefsNavAudio);
      TNavNode(navAudio).Tag := 29;
      navCW := tvNav.Items.Add(nil, SPrefsNavCWSettings);
      TNavNode(navCW).Tag := 11;
      navPaddlePTT := tvNav.Items.AddChild(navCW, SPrefsNavPaddleAndPTT);
      TNavNode(navPaddlePTT).Tag := 28;
      (* ONE HOME FOR CW (issue 235, NY4I: "I don't see a reason to have CW in
        multiple places").  The page that was Operating > CW, moved here by its
        nav entry alone -- its panel and Tag are unchanged. *)
      navOperatingCW := tvNav.Items.AddChild(navCW, SPrefsNavCWWhileOperating);
      TNavNode(navOperatingCW).Tag := NAV_OPERATINGCW;
      navCWCharacters := tvNav.Items.AddChild(navCW, SPrefsNavCWSpeedAndCharacters);
      TNavNode(navCWCharacters).Tag := NAV_CWCHARACTERS;
      navWebServer := tvNav.Items.Add(nil, SPrefsNavWebServer);
      TNavNode(navWebServer).Tag := 12;
      navTCIServer := tvNav.Items.Add(nil, SPrefsNavTCIServer);
      TNavNode(navTCIServer).Tag := 15;
      navExternalSoftware := tvNav.Items.Add(nil, SPrefsNavExternalSoftware);
      TNavNode(navExternalSoftware).Tag := 13;
      navWSJTX := tvNav.Items.AddChild(navExternalSoftware, 'WSJT-X');
      TNavNode(navWSJTX).Tag := 16;
      navExternalLogger := tvNav.Items.AddChild(navExternalSoftware, SPrefsNavExternalLogger);
      TNavNode(navExternalLogger).Tag := 17;
      navDXLab := tvNav.Items.AddChild(navExternalSoftware, 'DXLab');
      TNavNode(navDXLab).Tag := 18;
      // Not just MMTTY: this page also holds the shared DIGITAL PROGRAM PATH
      // and the fldigi host/port fields (BuildBindings, NAV_MMTTY) -- 'MMTTY'
      // here named the whole page after only one of the two engines it
      // configures, which is what an operator setting up fldigi actually saw.
      navMMTTY := tvNav.Items.AddChild(navExternalSoftware, 'Digital interface');
      TNavNode(navMMTTY).Tag := 19;
      navAdvanced := tvNav.Items.Add(nil, SPrefsNavAdvanced);
      TNavNode(navAdvanced).Tag := 14;

      // Collapsed at open, as the designed form was: an operator looking for
      // one setting should not be handed 27 lines.
      tvNav.FullCollapse;
   finally
      tvNav.Items.EndUpdate;
   end;
end;

(* THE NAVIGATION STRIP IS AS WIDE AS ITS WIDEST CAPTION. Its 170 px was sized
  for the English captions, so a longer translation was clipped ("Archivos y
  actualizacion..." for Files and updates, on gtk2). Every node is measured,
  children included -- the tree opens collapsed but they expand -- each at its
  own depth: one Indent per level plus the root's button column (ShowRoot).
  The vertical bar is counted because expanding a branch brings it up.

  THE FORM GROWS, THE PAGES DO NOT. The form is fixed-size and every page is a
  designed 675 px child of layContent (BuildPlacedBlock reads its page's
  ClientWidth), so
  a splitter could only squeeze the page; instead the strip, the search box
  and the form widen by the same amount and the content panel moves right.
  The footer buttons are anchored right and follow. Never past the screen's
  work area (GrowWithinRoom); never narrower than designed.

  Once, after BuildNavTree: a language takes effect at the next start, so the
  captions do not change while this form lives. *)
procedure TPrefsForm.FitNavWidth;
const
   NAV_TEXT_PAD = 4;   (* before the text and after it *)
var
   i:      integer;
   node:   TTreeNode;
   w:      integer;
   widest: integer;
   need:   integer;
   grow:   integer;
begin
   widest := 0;
   for i := 0 to tvNav.Items.Count - 1 do
      begin
      node := tvNav.Items[i];
      w := (node.Level + 1) * tvNav.Indent + TextWidthInFont(tvNav.Font, node.Text);
      if w > widest then
         begin
         widest := w;
         end;
      end;

   need := widest + 2 * NAV_TEXT_PAD + GetSystemMetrics(SM_CXVSCROLL);
   grow := GrowWithinRoom(need - tvNav.Width, Screen.WorkAreaWidth - Width);

   if grow > 0 then
      begin
      tvNav.Width     := tvNav.Width + grow;
      edtSearch.Width := edtSearch.Width + grow;
      layContent.Left := layContent.Left + grow;
      ClientWidth     := ClientWidth + grow;
      end;

   if logger.IsDebugEnabled then
      begin
      logger.Debug('[Prefs] navigation: widest caption needs %d px, grew %d -> strip %d, form %d',
                   [need, grow, tvNav.Width, Width]);
      end;
end;

procedure TPrefsForm.ForEachNavItem(const aVisit: TNavItemVisit);

   procedure Walk(const aItem: TTreeNode);
   var
      i: integer;
   begin
      aVisit(aItem);
      for i := 0 to aItem.Count - 1 do
         begin
         Walk(aItem.Items[i]);
         end;
   end;

var
   i: integer;
begin
   // RECURSIVE, AND DELIBERATELY NOT GlobalCount.
   //
   // TCustomTreeView.UpdateGlobalIndexes recurses into an item's children only
   // `if AItem.IsExpanded` (FMX.TreeView.pas:1582), so the global list STOPS AT
   // A COLLAPSED PARENT.  With the tree now starting collapsed, a GlobalCount
   // walk would never visit the children -- and the two things this walk does,
   // the chevron and CustomChildrenOffset, are needed by exactly those items.
   // The indent defect would have come straight back, and only for operators
   // who expanded a node, which is the worst kind of intermittent.
   // TOP-LEVEL nodes, then recurse.  The LCL tree exposes its roots through
   // Items.TopLvlItems; Items.Count would be every node at every depth and
   // would visit each child twice.
   for i := 0 to tvNav.Items.TopLvlCount - 1 do
      begin
      Walk(tvNav.Items.TopLvlItems[i]);
      end;
end;

procedure TPrefsForm.ApplyChevrons;
begin
   // EMPTY, AND THAT IS NOW DELIBERATE RATHER THAN AN OVERSIGHT.
   //
   // FMX had no expand indicator of its own, so this drew one per item.  The
   // LCL draws them natively from tvNav.Options, and the body was emptied in
   // the conversion -- but the option that makes them appear on a TOP-LEVEL
   // node, tvoShowRoot, was not set, so no chevron was drawn anywhere and the
   // four parents (Hardware, Operating, CW Settings, External Software) looked
   // like leaves.  treeview.inc:5574 is the rule:
   //
   //   HasExpandSign := ShowButtons and Node.HasChildren and
   //                    ((tvoShowRoot in Options) or (Node.Parent <> nil));
   //
   // Fixed in the .lfm (NY4I, 2026-08-21).  This routine and its call in
   // SelectFirstSection are kept as the named place that answers "where did
   // the chevrons go", and because a future custom glyph would go here.
end;


{ ------------------------------------------------------------- Station ----- }

function TPrefsForm.StationFields: TArray<TStationField>;
begin
   Result := [
      // Station identity
      MakeStationField('MY CALL',         edtMyCall),
      MakeStationField('MY NAME',         edtMyName),
      MakeStationField('MY GRID',         edtMyGrid),
      MakeStationField('MY ZONE',         edtMyZone),
      MakeStationField('MY ITU ZONE',     edtMyITUZone),
      // ONE control for MY STATE.  'MY QTH' is the SAME GLOBAL (@MyState) -- a
      // back-compat alias, like ICOM NETWORK USERNAME.  Two boxes would let
      // editing one silently change the other.  The alias row stays in CFGCA so
      // existing config files and multi-op peers keep working.
      MakeStationField('MY STATE',        edtMyState),
      MakeStationField('MY SECTION',      edtMySection),
      MakeStationField('MY COUNTRY',      edtMyCountry),
      MakeStationField('MY POSTAL CODE',  edtMyPostalCode),

      // Contest exchange
      MakeStationField('MY CHECK',        edtMyCheck),
      MakeStationField('MY PREC',         edtMyPrec),
      MakeStationField('MY FD CLASS',     edtMyFDClass),
      MakeStationField('MY FOC NUMBER',   edtMyFOCNumber),
      MakeStationField('MY IOTA',         edtMyIOTA),
      MakeStationField('MY LICENSE YEAR', edtMyLicenseYear),
      MakeStationField('MY PREFECTURE',   edtMyPrefecture),
      MakeStationField('MY POWER CLASS',  edtMyPowerClass),
      MakeStationField('MY MEMBER NO',    edtMyMemberNo),
      MakeStationField('MY BRANCH NUMBER', edtMyBranchNumber)
   ];
end;

function TPrefsForm.MakeStationField(const aCommand: string;
                                     const aEdit: TEdit): TStationField;
begin
   Result.Command := aCommand;
   Result.Edit    := aEdit;
end;

function TPrefsForm.StationFieldText(const aField: TStationField): string;
begin
   Result := Trim(aField.Edit.Text);
end;

function TPrefsForm.IsZoneField(const aField: TStationField; out aFact: TStationFact): boolean;
begin
   Result := Settings.StationFactOfCommand(aField.Command, aFact) and
             (aFact in [sfZone, sfItuZone]);
end;

(* How MY ZONE and MY ITU ZONE say that nobody stated one. *)
function UnstatedZone(aFact: TStationFact): string;
begin
   if aFact = sfItuZone then
      begin
      Result := '0';
      end
   else
      begin
      Result := '';
      end;
end;

function TPrefsForm.StationFieldSaveText(const aField: TStationField): string;
var
   fact: TStationFact;
begin
   Result := StationFieldText(aField);
   if IsZoneField(aField, fact) and
      ((Result = '') or (fact in FZonesFollowing)) then
      begin
      Result := UnstatedZone(fact);
      end;
end;

procedure TPrefsForm.FillFollowingZones;
var
   f: TStationField;
   fact: TStationFact;
begin
   BeginLoading;
   try
      for f in StationFields do
         begin
         if IsZoneField(f, fact) and (fact in FZonesFollowing) then
            begin
            SetStationFieldText(f, ZoneOfCallsign(fact, Trim(edtMyCall.Text)));
            end;
         end;
   finally
      EndLoading;
   end;
end;

(* ALWAYS INSIDE BeginLoading/EndLoading: the program filling a field is no
  edit. *)
procedure TPrefsForm.SetStationFieldText(const aField: TStationField;
                                         const aText: string);
begin
   aField.Edit.Text := LclText(aText);
end;

(* THE STATION FIELDS ARE CHECKED INLINE (NY4I, 2026-11-16).

  The rule is uStationFieldCheck.StationFieldProblem. NO DIALOG -- a modal at
  focus loss was "a very old school way to alert a user". A field that is
  wrong turns red and lblStationProblem, ONE line under the fields, names it
  and says why. Nothing takes focus while the operator works and nothing
  blocks tabbing.

    focus leaves a field   that field is judged, marked, and named
    a field is edited      its mark clears the moment it is right or empty
                           (it is not marked while being typed: "5" on the
                           way to "50" is not an error)
    the page loads/shows   EVERY field is judged, so a bad value stored in
                           the file is marked before anyone touches it
    Save, OK, Apply,       EVERY field is judged again; one still wrong
    Activate, the X        refuses the whole Station page (nothing on it is
                           written), the dialog stays open, the page is
                           shown and focus goes to the first wrong field

  EVERY FIELD, NOT ONLY THE EDITED ONES: NY4I fixed his section, pressed
  Save, and the park 'abcdedf' that had been LOADED from the file was saved
  with it, because it never lost focus.

  THE ONE EXCEPTION IS A DERIVATION. MY COUNTRY shows what TR4W worked out from
  the callsign when the operator stated none. That text is the program's, not
  the operator's, so it is not judged while it is still what the page loaded.
  (The zones need none: a zone from the callsign is always one the box takes.) *)
(* THE MAIN CALLSIGN ROW'S TEXT (issue 278): the heading from the group's
  resourcestring and the caption from the registered setting's own caption --
  the same two strings the generated row showed, so a language that reached
  them still does. The caption gains the ':' every other Station caption has. *)
procedure TPrefsForm.ApplyMainCallsignCaptions;
var
   s: TSettingBase;
begin
   lblMainCallHeading.Caption := SPrefsGroupStationCallsign;
   s := FindSetting('operating.ctrlj.mainCallsign');
   if s = nil then
      begin
      logger.Error('[Prefs] operating.ctrlj.mainCallsign is not a registered setting');
      lblMainCallsign.Caption := '';
      Exit;
      end;
   lblMainCallsign.Caption := LclText(s.Caption + ':');
end;

procedure TPrefsForm.WireStationFieldEvents;
var
   f: TStationField;
begin
   for f in StationFields do
      begin
      f.Edit.OnExit   := StationFieldExit;
      f.Edit.OnEnter  := StationFieldEnter;
      f.Edit.OnChange := StationFieldChange;
      end;
end;

function TPrefsForm.StationFieldProblemOf(const aField: TStationField): string;
var
   text: string;
begin
   Result := '';
   text := StationFieldText(aField);
   if LoadedValueIs(aField.Command, text) then
      begin
      if UnicodeSameText(aField.Command, 'MY COUNTRY') and (not Settings.My.CountryWasSet) then
         begin
         Exit;
         end;
      end;
   Result := StationFieldProblem(aField.Command, text);
end;

(* MARKED BY ITS TEXT COLOUR, red as lblClusterServerHint's warning is, and
  put back to the theme's own when fixed. Not the Hint: that carries the
  command's help (uSettingsBinding). *)
procedure TPrefsForm.SetStationProblem(const aFields: TArray<TStationField>;
                                       aIndex: integer; const aProblem: string);
begin
   if Length(FStationProblems) <> Length(aFields) then
      begin
      SetLength(FStationProblems, Length(aFields));
      end;
   FStationProblems[aIndex] := aProblem;
   if aProblem <> '' then
      begin
      aFields[aIndex].Edit.Font.Color := RoleColor(crErrorText);
      end
   else
      begin
      aFields[aIndex].Edit.Font.Color := clDefault;
      end;
end;

(* THE LINE UNDER THE FIELDS: the field at aPreferred if it is wrong, else the
  first wrong one, named by its own caption (the designed TInputCaption whose
  FocusControl it is, so it is translated as the page is). Empty when every
  field is right. aRefusedSave says the Station page was not saved. *)
procedure TPrefsForm.ShowStationProblem(const aFields: TArray<TStationField>;
                                        aPreferred: integer; aRefusedSave: boolean);
var
   i: integer;
   shown: integer;
   caption: string;
   text: string;
   parent: TWinControl;
begin
   shown := -1;
   if (aPreferred >= 0) and (aPreferred <= High(FStationProblems)) and
      (FStationProblems[aPreferred] <> '') then
      begin
      shown := aPreferred;
      end
   else
      begin
      for i := 0 to High(FStationProblems) do
         begin
         if FStationProblems[i] <> '' then
            begin
            shown := i;
            Break;
            end;
         end;
      end;

   if shown < 0 then
      begin
      lblStationProblem.Caption := '';
      Exit;
      end;

   caption := aFields[shown].Command;
   parent := aFields[shown].Edit.Parent;
   for i := 0 to parent.ControlCount - 1 do
      begin
      if (parent.Controls[i] is TStaticText) and
         (TStaticText(parent.Controls[i]).FocusControl = aFields[shown].Edit) then
         begin
         caption := Trim(UTF8Decode(TStaticText(parent.Controls[i]).Caption));
         Break;
         end;
      end;

   text := caption + ' ' + FStationProblems[shown];
   if aRefusedSave then
      begin
      text := UnicodeFormat(SStationPageNotSaved, [text]);
      end;
   lblStationProblem.Caption := LclText(text);
end;

(* EVERY FIELD JUDGED AND MARKED; the index of the first wrong one, or -1.
  The page-order answer is uStationFieldCheck.FirstStationFieldProblem's
  (pinned there); this adds the marks and the derivation exception. *)
function TPrefsForm.CheckAllStationFields(const aFields: TArray<TStationField>): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to High(aFields) do
      begin
      SetStationProblem(aFields, i, StationFieldProblemOf(aFields[i]));
      if (Result < 0) and (FStationProblems[i] <> '') then
         begin
         Result := i;
         end;
      end;
end;

(* THE SAVE GATE, asked by ApplyNow before anything is captured or written.
  A wrong field refuses the save: the Station page is shown, focus goes to
  that field, and the line says the page was not saved and why. *)
function TPrefsForm.StationPageReadyToSave: boolean;
var
   fields: TArray<TStationField>;
   first: integer;
begin
   fields := StationFields;
   first := CheckAllStationFields(fields);
   ShowStationProblem(fields, first, first >= 0);
   Result := first < 0;
   if not Result then
      begin
      FocusControlOnItsSection(fields[first].Edit);
      end;
end;

function TPrefsForm.StationFieldIndex(const aFields: TArray<TStationField>;
                                      Sender: TObject): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to High(aFields) do
      begin
      if aFields[i].Edit = Sender then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

(* FOCUS LEFT A FIELD: judge it, mark it, name it -- and, when it is wrong,
  queue the question whether focus goes back into it (HoldStationFocusAsync).
  Queued, not done here: changing focus inside the control's own OnExit
  fights the focus change still in progress, and only after it has finished
  is it known WHERE focus went. *)
procedure TPrefsForm.StationFieldExit(Sender: TObject);
var
   fields: TArray<TStationField>;
   i: integer;
   fact: TStationFact;
begin
   if Loading then
      begin
      Exit;
      end;
   fields := StationFields;
   i := StationFieldIndex(fields, Sender);
   if i < 0 then
      begin
      Exit;
      end;
   (* A zone box left empty shows the country file's zone again. *)
   if IsZoneField(fields[i], fact) and (StationFieldText(fields[i]) = '') then
      begin
      FillFollowingZones;
      end;
   SetStationProblem(fields, i, StationFieldProblemOf(fields[i]));
   ShowStationProblem(fields, i, False);

   if (FStationProblems[i] <> '') and (not FRestoringFocus) and
      (not FHoldPending) then
      begin
      FHoldPending := True;
      Application.QueueAsyncCall(HoldStationFocusAsync, i);
      end;
end;

(* The field focus was being put back into has it: the restore is over. *)
procedure TPrefsForm.StationFieldEnter(Sender: TObject);
var
   fields: TArray<TStationField>;
begin
   fields := StationFields;
   if FRestoringFocus and (StationFieldIndex(fields, Sender) = FHoldIndex) then
      begin
      FRestoringFocus := False;
      end;
end;

(* WHERE FOCUS IS NOW, in ShouldHoldFocus's terms. Anything that is not the
  Station page lets the operator go; see uStationFieldCheck.ShouldHoldFocus. *)
function TPrefsForm.StationFocusDestination: TStationFocusDestination;
var
   c: TWinControl;
begin
   if (not Visible) or (Screen.ActiveForm <> Self) then
      begin
      Result := sfdOutsideForm;
      Exit;
      end;
   c := ActiveControl;
   if c = nil then
      begin
      Result := sfdOtherControl;
      end
   else if c is TCustomButton then
      begin
      Result := sfdDialogButton;
      end
   else if c = tvNav then
      begin
      Result := sfdNavigation;
      end
   else if layStation.Visible and layStation.ContainsControl(c) then
      begin
      Result := sfdStationPage;
      end
   else
      begin
      Result := sfdOtherControl;
      end;
end;

(* THE CURSOR STAYS IN A WRONG FIELD (NY4I, 2026-11-16: "when there is an
  error, shouldn't the cursor be left in that field even if I hit tab?").
  Runs once the focus change that left the field is over. Focus goes back,
  text selected, only when ShouldHoldFocus says so -- a Tab or click within
  the Station page. Cancel, OK, Apply, another page, another window, a
  closing form and an emptied field are never held. When two fields are
  wrong, the one just left is the one held; the exit the restore causes in
  the other is ignored (FRestoringFocus).

  QueueAsyncCall, now that the program runs Application.Run (the timer note
  in FocusControlOnItsSection predates that). Removed in the destructor. *)
procedure TPrefsForm.HoldStationFocusAsync(aIndex: PtrInt);
var
   fields: TArray<TStationField>;
   edit: TEdit;
begin
   FHoldPending := False;
   if Loading then
      begin
      Exit;
      end;
   fields := StationFields;
   if (aIndex < 0) or (aIndex > High(fields)) or
      (aIndex > High(FStationProblems)) then
      begin
      Exit;
      end;
   edit := fields[aIndex].Edit;
   if not ShouldHoldFocus(FStationProblems[aIndex], Trim(edit.Text),
                          StationFocusDestination) then
      begin
      Exit;
      end;
   if not edit.CanFocus then
      begin
      Exit;
      end;

   FHoldIndex := aIndex;
   FRestoringFocus := True;
   edit.SetFocus;
   edit.SelectAll;
   (* Where focus moves at once, OnEnter has already cleared the flag; where
     it arrives later (gtk2), OnEnter clears it then. *)
   if edit.Focused then
      begin
      FRestoringFocus := False;
      end;
end;

(* A FIELD WAS EDITED: clear its mark the moment it is right or empty, and let
  the line move on to the next wrong field. A field still wrong keeps its
  mark until focus leaves it. *)
procedure TPrefsForm.StationFieldChange(Sender: TObject);
var
   fields: TArray<TStationField>;
   i: integer;
   fact: TStationFact;
begin
   if Loading then
      begin
      Exit;
      end;
   (* THE BLANKET DIRTY MARKER IS NOT HOOKED ON AN EDIT THAT ALREADY HAS AN
     OnChange (HookDirtyMarker never replaces one), so this handler owns the
     Dirty flag for these fields. Without it, typing in a Station field left
     Save greyed and only Save and close worked (found by the GUI case
     station-check, 2026-11-16; introduced by the inline validation). *)
   MarkDirty(Sender);
   fields := StationFields;
   i := StationFieldIndex(fields, Sender);
   if Sender = edtMyCall then
      begin
      FillFollowingZones;
      end
   else if (i >= 0) and IsZoneField(fields[i], fact) then
      begin
      (* Typed is the operator's; emptied is the country file's again, shown once
        he leaves the box (StationFieldExit) or saves. *)
      if StationFieldText(fields[i]) = '' then
         begin
         Include(FZonesFollowing, fact);
         end
      else
         begin
         Exclude(FZonesFollowing, fact);
         end;
      end;
   if (i < 0) or (StationFieldProblemOf(fields[i]) <> '') then
      begin
      Exit;
      end;
   SetStationProblem(fields, i, '');
   ShowStationProblem(fields, -1, False);
end;


{ ---------------------------------------------------- External Software ---- }

// Boolean CFGCA rows are text: BA[] is the table CheckCommand itself matches
// against, so reading and writing through it means the two cannot disagree
// about how TRUE is spelled.
{ THE STORED VALUE -- WHICH IS THE STARTUP DEFAULT, NOT THE LIVE ONE.

  This page EDITS the default.  For most settings the two are the same and the
  distinction never shows; for the ones whose live value legitimately moves
  during operation -- CODE SPEED by keystroke, the band map filters from their
  own menu -- showing the live value here would present a transient as if it
  were the configured default, and one save would make it one.

  What stops a save from clobbering the live value is not this function but
  ApplyIfChanged, which writes only the commands the operator actually edited.

  Live is still the fallback: a row the store has never held (and the handful
  with no single global to render) has nowhere else to come from. }
function TPrefsForm.CommandText(const aCommand: string): string;
begin
   Result := StationCommandValue(FStore, aCommand);

   // THE SNAPSHOT, taken here because this is what every hand-written panel
   // loads through -- one place rather than twenty-eight call sites.
   if FLoaded <> nil then
      begin
      FLoaded.Values[aCommand] := Result;
      end;
end;

(* Is aValue what the page loaded for aCommand -- the snapshot CommandText
  took? ApplyIfChanged's test, and the Station field check's. *)
function TPrefsForm.LoadedValueIs(const aCommand, aValue: string): boolean;
begin
   Result := (FLoaded <> nil) and (FLoaded.IndexOfName(aCommand) >= 0) and
             (FLoaded.Values[aCommand] = aValue);
end;

{ WRITE WHAT CHANGED.  See the long note on TSettingBinding.Save for why an
  untouched control must not be written: the same Preferences save that raised
  NY4I's band map display limit switched his All bands and All modes filters
  back on, because Save wrote every control on the page. }
function TPrefsForm.ApplyIfChanged(const aCommand, aValue: string): boolean;
begin
   if LoadedValueIs(aCommand, aValue) then
      begin
      Result := True;
      Exit;
      end;

   (* NOTED FOR THE OTHER POSITIONS, before the apply, and sent at SaveStore
     (issue 315) -- the hand-wired half of what TSettingBinding.Save does. *)
   NoteSharedPreferenceChange(aCommand);

   // THE REAL WRITE.  Not ApplyIfChanged -- calling itself here is what a
   // careless global rename did on 2026-08-25, and it recursed until the stack
   // gave out the first time NY4I changed CW speed.
   Result := ApplyAndStoreCommand(FStore, aCommand, aValue);
   if Result and (FLoaded <> nil) then
      begin
      FLoaded.Values[aCommand] := aValue;
      end;
   if not Result then
      begin
      FPagesRefused := FPagesRefused
         + SettingRefusedText(aCommand, Settings.ValueForLog(aCommand, aValue)) + sLineBreak;
      if FFirstRefusedOnPage = nil then
         begin
         FFirstRefusedOnPage := ControlForCommand(aCommand);
         end;
      end;
end;

function TPrefsForm.CommandBool(const aCommand: string): boolean;
begin
   Result := SameText(Trim(CommandText(aCommand)), string(BA[True]));
end;

function TPrefsForm.SetCommandBool(const aCommand: string; const aValue: boolean): boolean;
begin
   Result := ApplyIfChanged(aCommand, string(BA[aValue]));
end;


{ --------------------------------------------- DX cluster and band map ----- }


{ ------------------------------ SCP, network, appearance, backup ----------- }


procedure TPrefsForm.FillFromAllowedValues(const aCombo: TSearchBox;
                                           const aCommand: string);
var
   v: string;
   current: string;
   values: TArray<string>;
begin
   // Filled from CFGCA's own allow-list, never typed into the designer -- a
   // populated combo bakes itself into the .fmx resource, so a hand-entered
   // list becomes a permanent second copy that keeps working while it drifts
   // from the values the program actually accepts.
   current := CommandText(aCommand);

   values := CFGCommandAllowedValues(aCommand);

   (* THE SAME GUARD THE BOUND PATH HAS, for the same reason: a drop-down
     with nothing in it is always a defect and nothing else can see it. This
     is the HAND-WIRED path, which asks by command name and so goes on
     working when a setting leaves CFGCA -- but only because uCFG falls
     through to the settings model, and that fall-through is exactly the
     kind of thing that gets removed by someone tidying up. *)
   if Length(values) = 0 then
      begin
      logger.Error('[Preferences] %s fills a drop-down and offers no values '
                   + '-- the control will be empty', [aCommand]);
      end;

   aCombo.Items.BeginUpdate;
   try
      ClearComboItems(aCombo);
      for v in values do
         begin
         aCombo.Items.Add(v);
         end;
   finally
      aCombo.Items.EndUpdate;
   end;

   aCombo.ItemIndex := aCombo.Items.IndexOf(Trim(current));
end;

procedure TPrefsForm.BuildBindings;
begin
   // DECLARED ONCE, HERE, AND NOWHERE ELSE.  Each line says which control edits
   // which setting; load, save, validation, allow-lists and the
   // drop-down-versus-text-box decision all follow from the setting.  There is
   // deliberately no per-field code below this -- that is the whole point, and
   // the reason the older panels above still have hand-written Load/Save pairs
   // is only that they were written before this existed.
   DeclareAllSettings;

   if FCommandHelp = nil then
      begin
      FCommandHelp := TCommandHelp.Create(HelpDir, ActiveUILanguage);
      if FCommandHelp.NothingLoaded and not GHelpMissingLogged then
         begin
         (* Once per run, however many times Preferences is opened. *)
         GHelpMissingLogged := True;
         logger.Warn('[Prefs] No help catalogue found in "%s": Preferences tooltips will be empty. ' +
                     'An installed copy has help\ beside the program; a run from the tree needs ' +
                     'Build-App.ps1 to stage i18n\help_*.po there.', [HelpDir]);
         end;
      logger.Info('[Prefs] Setting tooltips: "%s" over English "%s" (UI language "%s")',
                  [FCommandHelp.LanguageFile, FCommandHelp.EnglishFile,
                   ActiveUILanguage]);
      end;

   FreeAndNil(FBindings);
   FBindings := TSettingBindings.Create(FCommandHelp);

   // Station: the station's own callsign, remembered for New Contest (issue 278)
   FBindings.Bind(edtMainCallsign,      'operating.ctrlj.mainCallsign');

   // Operating - CW
   FBindings.Bind(chkSayHiEnable,       'operating.cw.sayHi');
   FBindings.Bind(edtSayHiCutoff,       'operating.cw.sayHiRateCutoff');
   FBindings.Bind(chkKeypadCWMemories,  'operating.cw.keypadMemories');
   FBindings.Bind(cbxLeadingZeros,      'operating.cw.leadingZeros');
   FBindings.Bind(edtLeadingZeroChar,   'operating.cw.leadingZeroChar');
   FBindings.Bind(cbxDitDah,            'operating.cw.serial.ditDahRatio');
   FBindings.Bind(edtWeight,            'operating.cw.serial.weight');
   FBindings.Bind(chkFarnsworth,        'operating.cw.serial.farnsworth');
   FBindings.Bind(edtFarnsworthSpeed,   'operating.cw.serial.farnsworthSpeed');

   // CW Settings
   FBindings.Bind(chkCWEnable,             'cw.enable');
   FBindings.Bind(chkCWSpeedFromDatabase,  'cw.speedFromDatabase');
   FBindings.Bind(cbxCWSpeedIncrement,     'cw.speedIncrement');
   FBindings.Bind(edtCWTone,               'cw.tone');
   FBindings.Bind(chkCWMessagesChainable,  'cw.messagesChainable');
   FBindings.Bind(chkTuneWithDits,         'cw.tuneWithDits');
   FBindings.Bind(chkSendFourLetterCall,   'cw.sendFourLetterCall');
   FBindings.Bind(chkIncludeFKeyNumber,  'cw.includeFKeyNumber');

   FBindings.Bind(chkNoBorder,           'appearance.noBorder');
   FBindings.Bind(chkNoCaption,          'appearance.noCaption');
   FBindings.Bind(chkNoColumnHeader,     'appearance.noColumnHeader');
   FBindings.Bind(chkShowGridlines,      'appearance.showGridlines');
   FBindings.Bind(chkShowContestTimeLeft, 'appearance.showContestTimeLeft');
   FBindings.Bind(cbxLanguage,           'appearance.language');

   FBindings.Bind(chkDVKEnable,          'audio.dvk.enable');
   FBindings.Bind(chkDVKLocalizedMessages,
                                         'audio.dvk.localizedMessages');
   FBindings.Bind(chkUseRecordedSigns,   'audio.useRecordedSigns');
   FBindings.Bind(edtDVKPath,            'audio.dvk.path');
   FBindings.Bind(edtDVKRecorder,        'audio.dvk.recorder');

   // Paddle and PTT -- a CHILD of CW Settings, so the nav gains nothing
   // in height while collapsed. NY4I asked that the left pane never
   // need scrolling, and these ten settings would not fit on the CW
   // page itself.
   FBindings.Bind(edtPaddleSpeed,          'cw.paddle.speed');
   FBindings.Bind(edtPaddleTone,           'cw.paddle.monitorTone');
   FBindings.Bind(edtPaddleHold,           'cw.paddle.pttHoldCount');
   FBindings.Bind(chkSwapPaddles,          'cw.paddle.swap');
   FBindings.Bind(chkPTTEnable,            'ptt.enable');
   FBindings.Bind(edtPTTDelay,             'ptt.turnOnDelay');
   FBindings.Bind(chkNoPollDuringPTT,      'ptt.noPollDuringPTT');
   FBindings.Bind(chkPTTViaCommands,     'ptt.viaCommands');
   FBindings.Bind(chkPTTLockout,         'ptt.lockout');

   // Operating -- a NEW page on the parent nav node (Tag 21). It had a
   // node with children and no page of its own, so clicking it showed
   // nothing; Hardware already works this way.
   FBindings.Bind(chkAutoReturnToCQ,     'operating.autoReturnToCQ');
   (* AUTO CALL TERMINATE is no longer here: it is CW-only, so it went to CW
     Settings > Speed and characters with the two auto-send settings it works
     with (issue 235) -- see DeclarePrefsPlacements. *)
   FBindings.Bind(chkEscapeExitsSAP,     'operating.escapeExitsSAP');
   FBindings.Bind(chkLeaveCursorInCall,  'operating.leaveCursorInCall');
   FBindings.Bind(chkLogWithSingleEnter, 'operating.logWithSingleEnter');
   FBindings.Bind(chkSpaceBarDupeCheck,  'operating.spaceBarDupeCheck');
   FBindings.Bind(chkConfirmEditChanges, 'operating.confirmEditChanges');
   FBindings.Bind(chkAutoQSONumberDecrement,
                                         'operating.autoQSONumberDecrement');

   FBindings.Bind(chkPossibleCalls,      'scp.possibleCalls');
   FBindings.Bind(chkNameFlag,           'scp.nameFlag');
   FBindings.Bind(chkCallWindowShowAllSpots,
                                         'bandmap.callWindowShowAllSpots');
   FBindings.Bind(chkSwapPacketSpotRadios,
                                         'bandmap.swapPacketSpotRadios');
   FBindings.Bind(chkCheckLogFileSize,   'logging.checkLogFileSize');
   FBindings.Bind(chkUnknownCountryFile, 'logging.unknownCountryFile');
   FBindings.Bind(chkUpdateRestartFile,  'logging.updateRestartFile');

   // Operating - Bands
   FBindings.Bind(chkHFBands,   'operating.bands.hf');
   FBindings.Bind(chkWARCBands, 'operating.bands.warc');
   FBindings.Bind(chkVHFBands,  'operating.bands.vhf');

   // Operating - Two radio
   FBindings.Bind(chkTwoRadioMode,    'operating.tworadio.enable');
   FBindings.Bind(chkAltDBuffer,      'operating.tworadio.altDBuffer');
   FBindings.Bind(chkAltDCQ,          'operating.tworadio.altDCQ');
   FBindings.Bind(chkAlwaysBlindCQ,   'operating.tworadio.blindCQ');
   FBindings.Bind(chkSkipActiveBand,  'operating.tworadio.skipActiveBand');
   FBindings.Bind(chkInBandLockout,     'operating.tworadio.inBandLockout');
   FBindings.Bind(chkQSYInactive,       'operating.tworadio.qsyInactive');
   FBindings.Bind(chkSwapRelaySense,    'operating.tworadio.swapRelaySense');
   FBindings.Bind(chkWaitForStrength,   'operating.tworadio.waitForStrength');
   FBindings.Bind(chkMultiMultsOnly,    'network.multiMultsOnly');
   FBindings.Bind(chkIntercomFile,      'network.intercomFile');
   FBindings.Bind(chkNetAutoConnect,    'network.autoConnect');
   FBindings.Bind(chkNetShareSpots,     'network.shareSpots');

   // Operating - Online scoring
   FBindings.Bind(chkHamScoreEnable,  'scoring.hamscore.enable');
   FBindings.Bind(edtHamScoreURL,     'scoring.hamscore.url');
   FBindings.Bind(chkHamScoreVerify,  'scoring.hamscore.verifyServer');
   FBindings.Bind(chkScoreVerify,     'scoring.board.verifyServer');
   FBindings.Bind(edtHamScoreUser,    'scoring.hamscore.username');
   FBindings.Bind(edtHamScorePass,    'scoring.hamscore.password');
   FBindings.Bind(chkHamScoreContact, 'scoring.hamscore.contactInfo');
   FBindings.Bind(edtScorePostURL,    'scoring.board.postingUrl');
   FBindings.Bind(edtScoreReadURL,    'scoring.board.readingUrl');

   // DX cluster
   FBindings.Bind(chkClusterAtStartup, 'cluster.connectAtStartup');
   // NOT BOUND to a flat setting -- the CLUSTER DEFINITION owns this box.
   //
   // It was bound both ways: this binding wrote CONNECTION COMMAND to tr4w.ini,
   // while the control's OnChange captured the same text into the selected
   // cluster. Only one of them was ever read -- a connect sends the command in
   // the definition of the cluster it dials (uTelnet.ChooseSessionCluster) --
   // so the ini write was noise that looked authoritative to anyone who
   // opened the file, and an edit made here appeared to save to a setting that
   // could never win.
   //
   // The editor populates the box (LoadSelectedCluster) and captures it
   // (CaptureSelectedCluster), so removing the binding removes a writer, not a
   // reader.

   // THE GENERATED PAGES GO LAST, AND HAVE TO.
   //
   // Two reasons, both learned the hard way on 2026-08-16 by building them in
   // the constructor and getting three empty pages:
   //
   //   * DeclareAllSettings is called at the TOP of this routine, so before it
   //     runs the registry is empty and a generator finds nothing to render;
   //   * this routine does FreeAndNil(FBindings) and creates a new collection,
   //     which would throw away any binding made earlier.
   //
   // Building them here means the registry is populated and FBindings is the
   // one that survives, so a generated control loads and saves exactly like a
   // designed one.
   BuildGeneratedSections;

   // INDEX EAGERLY, so the coverage line is in every log rather than only in
   // one where somebody happened to search. "Every setting must be findable"
   // is a requirement now (NY4I, 2026-08-16), and a requirement whose only
   // evidence appears when a user exercises it is one nobody notices breaking.
   // The cost is a pass over ~230 bindings; the expensive part of opening this
   // window was never this, it was populating combos.
   BuildSearchIndex;

   (* AFTER FCommandHelp exists, which is the top of this routine. *)
   ApplyUnboundFieldHelp;
end;

(* THE CONTROLS THAT REACH NO TOOLTIP ANY OTHER WAY: not bound (Bind), not a
  hand-wired command (AddHandWiredToSearchIndex), not a Station field.  Most
  edit a library or a store (profiles, clusters, rotators, the TCI and logging
  stores) rather than a setting, so they have no registration to carry help.

  A control that edits what a real config command sets wears that command's
  help, so the text is shared rather than written twice: the log level, the
  continent, the HamLib flags, speed sync, the cluster's server and
  after-connect command, and the UDP flags.  The rest are PREFERENCES pseudo
  commands, help_en.po entries the setup wizard shares where it edits the same
  thing.  edtSearch has none: its TextHint is its help. *)
procedure TPrefsForm.ApplyUnboundFieldHelp;

   (* ONE ROW OF THE TABLE: the field, its caption (nil when there is none, or
     for a check box, whose caption is its own) and the help name.  Both get
     the same tooltip. *)
   procedure HintFromHelp(const aControl, aCaption: TControl; const aCommand: string);
   begin
      ApplyCommandHelpHint(aControl, FCommandHelp, aCommand);
      ApplyCommandHelpHint(aCaption, FCommandHelp, aCommand);
   end;

begin
   // Station profile
   HintFromHelp(cbxProfile,         nil,                'PREFERENCES PROFILE');
   HintFromHelp(cbxRadio1,          lblRadio1,          'PREFERENCES RADIO 1');
   HintFromHelp(cbxRadio2,          lblRadio2,          'PREFERENCES RADIO 2');
   HintFromHelp(cbxCW1,             lblCWOutput1,       'PREFERENCES CW OUTPUT 1');
   HintFromHelp(cbxCW2,             lblCWOutput2,       'PREFERENCES CW OUTPUT 2');
   HintFromHelp(chkSpeedSync1,      nil,                'RADIO ONE CW SPEED SYNC');
   HintFromHelp(chkSpeedSync2,      nil,                'RADIO TWO CW SPEED SYNC');
   HintFromHelp(chkSO2R,            nil,                'PREFERENCES SO2R ENABLED');
   HintFromHelp(chkAutoConnect,     nil,                'PREFERENCES CONNECT RADIOS AT STARTUP');

   // Station
   HintFromHelp(cbxMyContinent,     lblMyContinent,     'MY CONTINENT');

   // Appearance: the font dialog's button sets MAIN FONT and BOLD FONT
   HintFromHelp(btnChooseFont,      nil,                'MAIN FONT');

   // DX clusters
   HintFromHelp(edtClusterName,     lblClusterName,     'PREFERENCES CLUSTER NAME');
   HintFromHelp(cbxClusterServer,   lblClusterServer,   'TELNET SERVER');
   HintFromHelp(edtClusterLogin,    lblClusterLogin,    'PREFERENCES CLUSTER LOGIN');
   HintFromHelp(edtClusterPassword, lblClusterPassword, 'PREFERENCES CLUSTER PASSWORD');
   HintFromHelp(edtClusterCommand,  lblClusterCommand,  'CONNECTION COMMAND');

   // Rotators
   HintFromHelp(edtRotatorName,     lblRotatorName,     'PREFERENCES ROTATOR NAME');
   HintFromHelp(cbxRotatorType,     lblRotatorType,     'PREFERENCES ROTATOR TYPE');
   HintFromHelp(cbxRotatorPort,     lblRotatorPort,     'PREFERENCES ROTATOR PORT');
   HintFromHelp(edtRotatorBaud,     lblRotatorBaud,     'PREFERENCES ROTATOR BAUD RATE');
   HintFromHelp(edtRotatorIP,       lblRotatorIP,       'PREFERENCES ROTATOR IP ADDRESS');
   HintFromHelp(edtRotatorUDP,      lblRotatorUDP,      'PREFERENCES ROTATOR UDP PORT');
   HintFromHelp(edtRotatorTCP,      lblRotatorTCP,      'PREFERENCES ROTATOR TCP PORT');

   // Antennas
   HintFromHelp(edtAntennaName,      lblAntennaName,      'PREFERENCES ANTENNA NAME');
   HintFromHelp(edtAntennaBands,     lblAntennaBands,     'PREFERENCES ANTENNA BANDS');
   HintFromHelp(edtAntennaOffset,    lblAntennaOffset,    'PREFERENCES ANTENNA OFFSET');
   HintFromHelp(edtAntennaBeamwidth, lblAntennaBeamwidth, 'PREFERENCES ANTENNA BEAMWIDTH');
   HintFromHelp(cbxAntennaRotator,   lblAntennaTurnedBy,  'PREFERENCES ANTENNA ROTATOR');

   // TCI server (TCI DEBUG and TCI MAX TX SECONDS are the store's own names)
   HintFromHelp(chkTCIServer,       nil,                'PREFERENCES TCI SERVER');
   HintFromHelp(edtTCIPort,         lblTCIPort,         'PREFERENCES TCI PORT');
   HintFromHelp(chkTCIBindAll,      nil,                'PREFERENCES TCI LISTEN ON NETWORK');
   HintFromHelp(edtTCIMaxTx,        lblTCIMaxTx,        'TCI MAX TX SECONDS');

   // Logging
   HintFromHelp(cbxLogLevel,        lblLogLevel,        'DEBUG LOG LEVEL');
   HintFromHelp(chkTelnetDebug,     nil,                'TELNET DEBUG');
   HintFromHelp(chkTCIDebug,        nil,                'TCI DEBUG');
   HintFromHelp(chkHamLibDebug,     nil,                'HAMLIB DEBUG');
   HintFromHelp(chkHamLibTrace,     nil,                'HAMLIB TRACE');
   HintFromHelp(chkHamLibAsyncOnly, nil,                'HAMLIB ASYNC ONLY');

   // UDP broadcast
   HintFromHelp(chkUDPEnabled,      nil,                'PREFERENCES UDP BROADCAST ENABLED');
   HintFromHelp(chkUDPAllQSOs,      nil,                'UDP BROADCAST ALL QSOS');
end;


{ ------------------------------------------------------------ Rotators ----- }


{ ---------------------------------------------------------- DX clusters --- }

{ WHERE THE SHIPPED SERVER DIRECTORY LIVES.

  ONE EXPRESSION was not enough -- it also has to be the RIGHT one. This read
  ExtractFilePath(ParamStr(0)), the BINARY's directory, which is only the data
  directory when the exe happens to sit beside the data. Running the build-out
  binary with the working directory set to target -- how this is developed --
  put it in build-out, where there is no trcluster.dat, so the picker reported an
  empty directory while the DX Cluster window read the same file successfully
  from the working directory (NY4I again, 2026-08-31: "we did not find the
  trclusters file in the target if we were supposed to").

  uAppPaths.DataFilePath is the single rule for shipped read-only data, and this
  is its FIRST caller; the other 44 path sites still resolve their own way.
  See docs/OWED_BEFORE_CROSS_PLATFORM.md item 3.

  THE NAME IS UPPERCASE AND THE FILE ON DISK IS LOWERCASE (trcluster.dat).
  Windows does not care; macOS and Linux will. Do not "fix" the case here in
  isolation -- it has to be settled for every shipped data file at once, with
  DataFilePath as the place to do it. }
function ClusterDirectoryPath: string;
begin
   (* Case-tolerant: the repository ships this one as trcluster.dat. *)
   Result := ExistingDataFile(DataFilePath('TRCLUSTER.DAT'));
end;

function LoadClusterDirectory(const aInto: TStrings): boolean;
var
   fileName: string;
   lines, kept: TStringList;
   i: integer;
   line: string;
begin
   Result := False;
   fileName := ClusterDirectoryPath;
   if not FileTextExists(fileName) then
      begin
      { SAY THE FILE WAS NOT THERE, and say WHERE we looked.

        Without this the operator gets an empty picker and a log line reading
        "0 entries", which is what an EMPTY file would also produce -- so the
        one number that could have explained it says the same thing for two
        different causes.

        It is not hypothetical. NY4I hit exactly this on 2026-08-30 running
        the binary from build-out\ while the data sits in tr4w\target\:
        this routine resolves TRCLUSTER.DAT beside the BINARY, and the DX
        Cluster window resolves it against the WORKING DIRECTORY, so the
        window listed servers and the picker did not. Two rules, one
        filename, and nothing said so. See
        docs\OWED_BEFORE_CROSS_PLATFORM.md item 3 for the fix to the rules
        themselves; this line is what makes the NEXT instance self-
        diagnosing rather than a conversation. }
      logger.Warn('[Prefs] cluster directory not found at %s -- the server '
                  + 'picker will be empty. It is read from beside the '
                  + 'program, not from the working directory.', [fileName]);
      Exit;
      end;

   lines := TStringList.Create;
   kept  := TStringList.Create;
   try
      lines.LoadFromFile(fileName);
      for i := 0 to lines.Count - 1 do
         begin
         line := Trim(lines[i]);
         // Skip blanks and anything that looks like a comment.  The file
         // is hand-maintained and has picked up both over the years.
         if (line <> '') and (line[1] <> ';') and (line[1] <> '#') then
            begin
            kept.Add(line);
            end;
         end;
      (* SHOWN SORTED, FILE UNTOUCHED (NY4I, 2026-12-14): host names first and
        IPv4 addresses after them, by their numbers -- see
        uListOrder.CompareClusterServers.
        The file's order means nothing: no caller picks a row by position, and
        the chosen server is kept as its text (TDXClusterDefinition.Server). *)
      SortClusterServerLines(kept);
      aInto.AddStrings(kept);
   finally
      kept.Free;
      lines.Free;
   end;
   Result := True;
end;

{ Say beside the drop-down whether there is a directory to drop down.

  CHEAP, so it can run when the page loads rather than waiting for the combo to
  be focused: an existence test, not the 726-line parse. The parse stays on
  OnEnter where it was measured and put.

  IN PLACE OF THE NORMAL HINT, not beside it. The normal hint says "the
  drop-down lists the servers in TRCLUSTER.DAT" -- with no file that sentence
  is false, and a wrong hint next to a right warning is worse than either
  alone. }
procedure TPrefsForm.ShowClusterDirectoryState;
begin
   if FileTextExists(ClusterDirectoryPath) then
      begin
      lblClusterServerHint.Caption   := TC_CLUSTERSERVERHINT;
      lblClusterServerHint.Font.Color := QuietText;
      end
   else
      begin
      lblClusterServerHint.Caption   := TC_CLUSTERDIRMISSING;
      lblClusterServerHint.Font.Color := RoleColor(crErrorText);
      end;
end;

procedure TPrefsForm.LoadClusterServerList;
var
   sw: TStopwatch;
begin
   // THE PUBLIC DIRECTORY, offered as a picker.  TRCLUSTER.DAT is ~15 KB of
   // host:port lines that ship with TR4W -- it is not the operator's list, it
   // is the list they choose FROM.  Their own servers, with credentials, are
   // the library above.
   //
   // Editable, not a closed list: a club or a private node will not be in the
   // file, and refusing to accept one would make the picker a cage.
   //
   // ONCE PER PROGRAM RUN, AND NOT BEFORE IT IS LOOKED AT.  Measured 2026-08-11:
   // 726 entries cost 1.8 SECONDS, because FMX builds a styled list item per
   // entry.  It was being paid twice on every load -- RefreshProfileCombo fires
   // the profile OnChange, which re-enters RefreshProfileFields -- and a load
   // happens on construction AND inside DiscardChanges, so opening Preferences
   // cost 3.9 s and cancelling out of it cost another 3.6 s (NY4I felt both).
   //
   // The guard is correct rather than merely cheap: the file is read-only data
   // shipped with the program, so it cannot change while TR4W is running, and
   // rebuilding an identical list can only ever cost time.  The one caller that
   // legitimately wants it fresh is a hypothetical "reload the directory"
   // action, which would clear the flag.
   if FClusterServersLoaded then
      begin
      Exit;
      end;
   FClusterServersLoaded := True;
   sw := TStopwatch.StartNew;

   // THE WAIT CURSOR, for the one operation on this form that visibly takes
   // time.  Nearly two seconds of frozen UI with no acknowledgement reads as a
   // hang, and the operator's instinct is to click again -- which on a combo
   // means a second DropDown arriving while the first is still building.
   //
   // WIN32 SetCursor, NOT the FMX Cursor property, and the difference is the
   // whole point.  Assigning Cursor asks FMX to apply the change on the next
   // WM_SETCURSOR -- but this routine then blocks the UI thread outright, so no
   // message is pumped, the change is never applied, and it has already been
   // restored by the time one is.  Setting Cursor := crHourGlass here produced
   // no visible indication at all (NY4I, 2026-08-11).
   //
   // SetCursor takes effect immediately, and it STAYS for exactly the same
   // reason the property does not: nothing is pumping the messages that would
   // reset it. That makes the blocked thread work in our favour rather than
   // against us. Windows restores the cursor naturally on the first
   // WM_SETCURSOR after we return.
   ShowBusyCursor;
   cbxClusterServer.Items.BeginUpdate;
   try
      cbxClusterServer.ClearItems;
      LoadClusterDirectory(cbxClusterServer.Items);
   finally
      cbxClusterServer.Items.EndUpdate;
      // In the finally: a directory file that throws mid-load must not leave the
      // operator with a permanent hourglass on a window that is working fine.
      RestoreCursor;
   end;

   // Info, and it names the count: this is the one remaining pause an operator
   // can feel, it happens once, and the number tells the next reader whether it
   // is the file that grew or FMX that got slower.
   logger.Info('[Prefs] cluster directory: %d entries in %d ms (once per run)',
               [cbxClusterServer.Items.Count, sw.ElapsedMilliseconds]);
end;

const
   // A TICK ON THE ACTIVE ROW.  TR4W connects to exactly one cluster, and until
   // now the list gave no sign of which -- the only indication was the
   // "Connecting to:" label above the fields, which is nowhere near the list the
   // operator is reading (NY4I, 2026-08-11).
   //
   // As a code point, NOT as a literal tick in the source.  A non-ASCII byte in
   // a .pas is decoded with the build machine's ANSI codepage unless the file
   // carries a BOM, which is the silent-corruption trap the lang files are
   // documented for.  #$2713 cannot be corrupted by a re-save.
   CLUSTER_ACTIVE_MARK   = #$2713 + ' ';
   // Same width, so the names line up whether or not a row is ticked.
   CLUSTER_INACTIVE_MARK = '  ';

// The one place that spells a cluster's row, so the list built by LoadClusterList
// and the row rewritten on every keystroke cannot drift into two formats.
function ClusterRowText(const aCluster: TClusterDefinition;
                        const aIsActive: boolean): string;
var
   mark: string;
begin
   if aIsActive then
      begin
      mark := CLUSTER_ACTIVE_MARK;
      end
   else
      begin
      mark := CLUSTER_INACTIVE_MARK;
      end;

   Result := Format('%s%s  -  %s', [mark, aCluster.Name, aCluster.Server]);
end;

function TPrefsForm.ClusterIsActive(const aCluster: TClusterDefinition): boolean;
begin
   (* THE STORE'S ANSWER, by id (issue 514). Compared by name, a new cluster
     whose name passed through the active one's while it was typed read as the
     active one too. *)
   Result := (aCluster <> nil) and (aCluster = FStore.ActiveCluster);
end;

procedure TPrefsForm.ShowClusterRow(const aIndex: integer;
                                    const aCluster: TClusterDefinition);
begin
   if (aIndex < 0) or (aIndex >= lstClusters.Items.Count) or (aCluster = nil) then
      begin
      Exit;
      end;

   SetListItemText(lstClusters, aIndex,
                   ClusterRowText(aCluster, ClusterIsActive(aCluster)));
end;

// Every row, because the tick MOVES: making one cluster active un-ticks
// whichever held it.  Rewriting only the newly active row would leave two ticks
// on screen, and a list claiming two active clusters is worse than one claiming
// none.
procedure TPrefsForm.RefreshClusterRows;
var
   i: integer;
begin
   for i := 0 to FStore.ClusterCount - 1 do
      begin
      ShowClusterRow(i, FStore.Cluster(i));
      end;
end;

procedure TPrefsForm.LoadClusterList;
var
   i: integer;
   keep, active: integer;
begin
   // NOT LoadClusterServerList.  The directory is populated when the DX Cluster
   // section is first opened (see tvNavChange), not whenever the operator's own
   // cluster library is refreshed -- the two lists have nothing to do with each
   // other, and coupling them is what put a 1.8 s file load on the path of every
   // add, remove and cancel.
   //
   // The stored server still SHOWS with the list empty: with FreeText the text
   // is independent of the Items.
   keep := lstClusters.ItemIndex;
   lstClusters.Items.BeginUpdate;
   try
      ClearListItems(lstClusters);
      for i := 0 to FStore.ClusterCount - 1 do
         begin
         lstClusters.Items.Add(ClusterRowText(FStore.Cluster(i),
                                              ClusterIsActive(FStore.Cluster(i))));
         end;
   finally
      lstClusters.Items.EndUpdate;
   end;

   // OPEN ON THE ACTIVE ONE, same rule as the rotator list and for the same
   // reason: the tick sat on one cluster while the fields below described
   // another, so the page contradicted itself on open.
   if (keep >= 0) and (keep < lstClusters.Items.Count) then
      begin
      lstClusters.ItemIndex := keep;
      end
   else if lstClusters.Items.Count > 0 then
      begin
      active := -1;
      for i := 0 to FStore.ClusterCount - 1 do
         begin
         if ClusterIsActive(FStore.Cluster(i)) then
            begin
            active := i;
            end;
         end;
      if (active >= 0) and (active < lstClusters.Items.Count) then
         begin
         lstClusters.ItemIndex := active;
         end
      else
         begin
         lstClusters.ItemIndex := 0;
         end;
      end;

   ShowActiveCluster;
   ShowSelectedCluster;
end;

procedure TPrefsForm.ShowActiveCluster;
begin
   if FStore.ActiveCluster <> nil then
      begin
      lblActiveCluster.Caption := 'Connecting to: ' + FStore.ActiveCluster.Name +
                               '  -  ' + FStore.ActiveCluster.Server;
      end
   else
      begin
      // SAID PLAINLY.  A cluster page listing three servers while connecting to
      // none is the kind of thing an operator discovers mid-contest.
      lblActiveCluster.Caption := 'Connecting to: (none chosen -- select one and press Use this)';
      end;
end;

procedure TPrefsForm.ShowSelectedCluster;
var
   c: TClusterDefinition;
   have: boolean;
begin
   have := (lstClusters.ItemIndex >= 0) and (lstClusters.ItemIndex < FStore.ClusterCount);

   // Nothing selected means nothing to edit -- the same rule as the rotator
   // page.  Fields that merely LOOK empty still accept typing, and that typing
   // goes nowhere.
   edtClusterName.Enabled     := have;
   cbxClusterServer.Enabled   := have;
   edtClusterLogin.Enabled    := have;
   edtClusterPassword.Enabled := have;
   edtClusterCommand.Enabled  := have;
   btnRemoveCluster.Enabled   := have;
   btnUseCluster.Enabled      := have;

   if not have then
      begin
      edtClusterName.Text     := '';
      cbxClusterServer.Text   := '';
      edtClusterLogin.Text    := '';
      edtClusterPassword.Text := '';
      edtClusterCommand.Text  := '';
      ShowClusterNameNote;
      Exit;
      end;

   BeginLoading;
   try
      c := FStore.Cluster(lstClusters.ItemIndex);
      edtClusterName.Text     := c.Name;
      cbxClusterServer.Text   := c.Server;
      edtClusterLogin.Text    := c.LoginCall;
      edtClusterPassword.Text := c.Password;
      edtClusterCommand.Text  := c.ConnectCommand;
   finally
      EndLoading;
   end;
   ShowClusterNameNote;
end;

(* THE NAME IN THE BOX IS ANOTHER CLUSTER'S.  It is not stored while it is:
  the cluster keeps the last name of its own, the box keeps what was typed. *)
function TPrefsForm.ClusterNameIsTaken: boolean;
var
   other: integer;
begin
   other := FStore.IndexOfCluster(Trim(edtClusterName.Text));
   Result := (lstClusters.ItemIndex >= 0) and
             (other >= 0) and
             (other <> lstClusters.ItemIndex);
end;

procedure TPrefsForm.ShowClusterNameNote;
begin
   if ClusterNameIsTaken then
      begin
      lblClusterNameNote.Caption := Format(SClusterNameTaken, [Trim(edtClusterName.Text)]);
      end
   else
      begin
      lblClusterNameNote.Caption := '';
      end;
end;

procedure TPrefsForm.CaptureSelectedCluster;
var
   c: TClusterDefinition;
begin
   if Loading then
      begin
      Exit;
      end;
   if (lstClusters.ItemIndex < 0) or (lstClusters.ItemIndex >= FStore.ClusterCount) then
      begin
      Exit;
      end;

   c := FStore.Cluster(lstClusters.ItemIndex);
   // A blank name keeps the old one: this runs on every keystroke, and the box
   // is empty for a moment whenever somebody clears it to retype.
   if (Trim(edtClusterName.Text) <> '') and
      (not ClusterNameIsTaken) then
      begin
      c.Name := Trim(edtClusterName.Text);
      end;
   ShowClusterNameNote;

   c.Server         := Trim(cbxClusterServer.Text);
   c.LoginCall      := Trim(edtClusterLogin.Text);
   // NOT trimmed -- a password may legitimately begin or end with a space.
   c.Password       := edtClusterPassword.Text;
   c.ConnectCommand := Trim(edtClusterCommand.Text);

   // THE LIST ROW FOLLOWS THE EDIT.  Without this the row kept the name it was
   // created with -- NY4I typed a whole HamAlert definition and the list still
   // read "Cluster  -", which makes it look as though nothing was recorded.
   //
   // ListItems[].Text, not Items[] and not a rebuild: assigning to Items fires
   // the list's OnChange, which re-enters ShowSelectedCluster and reloads every
   // field from the store MID-KEYSTROKE -- moving the caret and undoing what is
   // being typed.
   ShowClusterRow(lstClusters.ItemIndex, c);
   (* AFTER the edit is in the store, or the line is one keystroke behind. *)
   ShowActiveCluster;

   // Set HERE rather than in each of the five handlers, so the sixth cannot
   // forget it.  Below the Loading guard on purpose: loading the form is not
   // an edit, and marking it dirty would arm the unsaved-changes prompt on a
   // window nobody has touched.
   Dirty := True;
end;

procedure TPrefsForm.lstClustersChange(Sender: TObject; User: boolean);
begin
   ShowSelectedCluster;
end;

procedure TPrefsForm.cbxClusterServerChange(Sender: TObject);
begin
   CaptureSelectedCluster;
end;

// THE DIRECTORY IS BUILT WHEN THE OPERATOR REACHES THE CONTROL -- N1MM's
// behaviour, which NY4I asked for after seeing it.  It is the honest place for
// the cost: a list being assembled is what a click on a drop-down leads someone
// to expect, whereas the same pause on merely opening a tab reads as a slow
// program.
//
// OnEnter, not the moment the list opens: an empty list never opens.
//
// LoadClusterServerList is idempotent, so only the first visit pays.
procedure TPrefsForm.cbxClusterServerEnter(Sender: TObject);
begin
   LoadClusterServerList;
end;

procedure TPrefsForm.edtClusterNameChange(Sender: TObject);
begin
   CaptureSelectedCluster;
end;

procedure TPrefsForm.edtClusterLoginChange(Sender: TObject);
begin
   CaptureSelectedCluster;
end;

procedure TPrefsForm.edtClusterPasswordChange(Sender: TObject);
begin
   CaptureSelectedCluster;
end;

procedure TPrefsForm.edtClusterCommandChange(Sender: TObject);
begin
   CaptureSelectedCluster;
end;

procedure TPrefsForm.btnAddClusterClick(Sender: TObject);
var
   c: TClusterDefinition;
begin
   c := TClusterDefinition.Create;
   c.Name := FStore.UniqueClusterName(SDefaultClusterName);

   if not FStore.AddCluster(c) then
      begin
      // AddCluster does not free on refusal -- the caller still owns it.
      c.Free;
      Exit;
      end;

   // THE FIRST ONE BECOMES ACTIVE.  An operator who defines exactly one cluster
   // means that one; making them press Use this as well would be ceremony.
   if FStore.ClusterCount = 1 then
      begin
      FStore.ActiveClusterId := c.Id;
      end;

   LoadClusterList;
   lstClusters.ItemIndex := FStore.ClusterCount - 1;
   ShowSelectedCluster;
end;

procedure TPrefsForm.btnRemoveClusterClick(Sender: TObject);
var
   i: integer;
begin
   i := lstClusters.ItemIndex;
   if (i < 0) or (i >= FStore.ClusterCount) then
      begin
      Exit;
      end;

   if MessageDlg(Format(TC_REMOVECLUSTERS, [FStore.Cluster(i).Name]),
                 TMsgDlgType.mtConfirmation,
                 [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
      begin
      Exit;
      end;

   FStore.DeleteCluster(i);
   LoadClusterList;
end;

procedure TPrefsForm.btnUseClusterClick(Sender: TObject);
begin
   if (lstClusters.ItemIndex < 0) or (lstClusters.ItemIndex >= FStore.ClusterCount) then
      begin
      Exit;
      end;

   FStore.ActiveClusterId := FStore.Cluster(lstClusters.ItemIndex).Id;
   ShowActiveCluster;
   RefreshClusterRows;
   // Choosing where to connect IS a change to be saved.  Without this the tick
   // moves, the operator closes the window, and the choice is gone.
   Dirty := True;

   // NOT reconnected here.  Dropping a live cluster connection the moment
   // somebody clicks in a settings window would lose the spots on screen; the
   // choice takes effect on the next connect, which the operator controls.
end;

(* A ROTATOR ROW: its name, its type and the antennas it turns.  ANTENNAS ARE
  THE ONLY SOURCE of which bands a rotator serves, and whether it turns at all
  (NY4I, 2026-12-07; a legacy Bands claim is migrated into an antenna on load,
  uRadioConfigStore.MigrateRotatorBands).  So there is no "in use" tick: a
  rotator that turns no antenna says it does not turn, and the first rotator of
  a station with no antennas says "all bands" (TRadioConfigStore.RotatorIsLive).
  RotatorTurnsAntenna is asked per antenna, so an id naming an antenna that is
  gone is never shown. *)
function RotatorRowText(const aStore: TRadioConfigStore;
                        const aRotator: TRotatorDefinition): string;
var
   antennas: string;
   i: integer;
   a: TAntennaDefinition;
begin
   antennas := '';
   for i := 0 to aStore.AntennaCount - 1 do
      begin
      a := aStore.Antenna(i);
      if aStore.RotatorTurnsAntenna(aRotator, a.Id) then
         begin
         if antennas <> '' then
            begin
            antennas := antennas + ', ';
            end;
         antennas := antennas + a.Name;
         end;
      end;

   if (antennas = '') and aStore.RotatorIsLive(aRotator) then
      begin
      antennas := SAntennaAllBands;
      end
   else if antennas = '' then
      begin
      antennas := SRotatorNoAntennaRow;
      end;

   Result := Format('%s [%s]  -  %s',
      [aRotator.Name, RotatorDisplayName(aRotator.RotatorId), antennas]);
end;

procedure TPrefsForm.ShowRotatorRow(const aIndex: integer;
                                    const aRotator: TRotatorDefinition);
begin
   if (aIndex < 0) or (aIndex >= lstRotators.Items.Count) or (aRotator = nil) then
      begin
      Exit;
      end;

   SetListItemText(lstRotators, aIndex,
                   LclText(RotatorRowText(FStore, aRotator)));
end;

(* EVERY ROTATOR ROW, re-worded in place.  A row names the antennas its rotator
  turns, so a tick, a rename or a removal on the Antennas page changes it.
  Row i is FStore.Rotator(i) only while the counts agree; otherwise the list
  is rebuilt the next time the Rotators page loads it. *)
procedure TPrefsForm.ShowAllRotatorRows;
var
   i: integer;
begin
   if lstRotators.Items.Count <> FStore.RotatorCount then
      begin
      Exit;
      end;

   for i := 0 to FStore.RotatorCount - 1 do
      begin
      ShowRotatorRow(i, FStore.Rotator(i));
      end;
end;

procedure FillRotatorTypeCombo(const aCombo: TSearchBox);
var
   id: string;
begin
   aCombo.Items.BeginUpdate;
   try
      ClearComboItems(aCombo);
      for id in RegisteredRotatorIds do
         begin
         AddComboItem(aCombo, RotatorDisplayName(id), id);
         end;
   finally
      aCombo.Items.EndUpdate;
   end;
end;

procedure TPrefsForm.LoadRotatorList;
var
   i: integer;
   keep: integer;
   enumerator: TComPortEnumerator;
begin
   // THE TYPE LIST COMES FROM THE REGISTRY, never from the designer.  Same rule
   // as the log level and the external-logger list: a combo populated in the
   // designer bakes itself into the .fmx and becomes a second copy that keeps
   // working while it drifts.  Add a rotator driver and it appears here with no
   // edit to this form -- which is the whole promise of the factory.
   FillRotatorTypeCombo(cbxRotatorType);

   // THE PORTS THAT ACTUALLY EXIST, through the same enumerator the radio
   // editor uses -- not a hopeful SERIAL 1..64.  NY4I asked for this and it is
   // the right call twice over: a list of sixty-four mostly-imaginary ports
   // makes the operator hunt for the real one, and the friendly name is what
   // tells a CP210x apart from an FTDI when a station has four of them.
   //
   // The CAPTION carries the friendly name; the ITEM'S TAG carries the config
   // value.  Storing what is displayed would put 'COM17 - Silicon Labs CP210x'
   // into the settings file, which is the corruption the legacy dialog had to
   // be fixed for.
   cbxRotatorPort.Items.BeginUpdate;
   try
      enumerator := TComPortEnumerator.Create;
      try
         enumerator.Refresh;
         FillSerialPortCombo(cbxRotatorPort, enumerator);
      finally
         enumerator.Free;
      end;
   finally
      cbxRotatorPort.Items.EndUpdate;
   end;

   keep := lstRotators.ItemIndex;
   lstRotators.Items.BeginUpdate;
   try
      ClearListItems(lstRotators);
      for i := 0 to FStore.RotatorCount - 1 do
         begin
         lstRotators.Items.Add(LclText(RotatorRowText(FStore, FStore.Rotator(i))));
         end;
   finally
      lstRotators.Items.EndUpdate;
   end;

   // KEEP THE OPERATOR'S SELECTION on a redraw, and OPEN on the first rotator.
   //
   // `keep` is >= 0 only when this is a REDRAW of a list the operator was
   // already working in, so their selection survives Add and Remove.
   if (keep >= 0) and (keep < lstRotators.Items.Count) then
      begin
      lstRotators.ItemIndex := keep;
      end
   else if lstRotators.Items.Count > 0 then
      begin
      lstRotators.ItemIndex := 0;
      end;

   ShowSelectedRotator;
end;

procedure TPrefsForm.ShowSelectedRotator;
var
   r: TRotatorDefinition;
   transport: TRotatorTransport;
   baud: integer;
begin
   CancelRotatorFind;
   if (lstRotators.ItemIndex < 0) or (lstRotators.ItemIndex >= FStore.RotatorCount) then
      begin
      edtRotatorName.Text  := '';
      edtRotatorBaud.Text  := '';
      edtRotatorIP.Text    := '';
      edtRotatorUDP.Text   := '';
      edtRotatorTCP.Text   := '';
      cbxRotatorType.ItemIndex := -1;
      cbxRotatorPort.ItemIndex := -1;

      // NOTHING SELECTED MEANS NOTHING TO EDIT (NY4I).  The fields were merely
      // cleared, so an empty page still accepted typing -- which went nowhere,
      // because CaptureSelectedRotator has no rotator to write to.  A control
      // that takes input and discards it is worse than one that refuses it.
      // Add... is what creates something to edit.
      edtRotatorName.Enabled  := False;
      cbxRotatorType.Enabled  := False;
      cbxRotatorPort.Enabled  := False;
      edtRotatorBaud.Enabled  := False;
      edtRotatorIP.Enabled    := False;
      edtRotatorUDP.Enabled   := False;
      edtRotatorTCP.Visible   := False;
      lblRotatorTCP.Visible   := False;
      btnFindRotator.Visible  := False;
      btnRemoveRotator.Enabled := False;
      Exit;
      end;

   // Something is selected, so the fields that apply to it come back.  Which of
   // the transport fields apply is decided below, by asking the driver.
   edtRotatorName.Enabled   := True;
   cbxRotatorType.Enabled   := True;
   btnRemoveRotator.Enabled := True;

   BeginLoading;
   try
      r := FStore.Rotator(lstRotators.ItemIndex);
      edtRotatorName.Text := r.Name;
      SelectByTag(cbxRotatorType, r.RotatorId);
      // A STORED PORT THAT IS NO LONGER PLUGGED IN still has to show.  Adding
      // it back rather than selecting nothing is what stops opening this page
      // on a machine with the interface unplugged from silently clearing the
      // operator's rotator port.
      // uLCLFormHelpers.SelectStoredPort -- the one rule every port editor
      // uses; this was a copy of it with an untranslated caption.
      SelectStoredPort(cbxRotatorPort, r.ControlPort);

      // Blank rather than 0: 0 means "the type's own default", and showing it
      // as a number invites the operator to treat it as a chosen value.
      if r.BaudRate > 0 then
         begin
         edtRotatorBaud.Text := IntToStr(r.BaudRate);
         end
      else
         begin
         edtRotatorBaud.Text := '';
         end;

      edtRotatorIP.Text := r.IPAddress;
      if r.UDPPort > 0 then
         begin
         edtRotatorUDP.Text := IntToStr(r.UDPPort);
         end
      else
         begin
         edtRotatorUDP.Text := '';
         end;
      if r.TCPPort > 0 then
         begin
         edtRotatorTCP.Text := IntToStr(r.TCPPort);
         end
      else
         begin
         edtRotatorTCP.Text := '';
         end;

      transport := RotatorTransportFor(r.RotatorId, baud);
      // The greyed hint shows what this type uses when the box is left
      // blank, so the default is visible without being typed in and
      // thereby frozen against a later change.
      if baud > 0 then
         begin
         edtRotatorBaud.TextHint := IntToStr(baud);
         end
      else
         begin
         edtRotatorBaud.TextHint := '';
         end;

      cbxRotatorPort.Enabled := transport = rotSerial;
      edtRotatorBaud.Enabled := transport = rotSerial;
      edtRotatorIP.Enabled   := transport <> rotSerial;
      edtRotatorUDP.Enabled  := transport = rotUDP;
      edtRotatorTCP.Visible  := transport = rotTCP;
      lblRotatorTCP.Visible  := edtRotatorTCP.Visible;
      btnFindRotator.Visible := edtRotatorTCP.Visible;
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.CaptureSelectedRotator;
var
   r: TRotatorDefinition;
   n: integer;
begin
   if Loading then
      begin
      Exit;
      end;
   if (lstRotators.ItemIndex < 0) or (lstRotators.ItemIndex >= FStore.RotatorCount) then
      begin
      Exit;
      end;

   r := FStore.Rotator(lstRotators.ItemIndex);

   // A blank name keeps the old one rather than raising: this runs on every
   // keystroke, and the box is momentarily empty whenever somebody clears it to
   // retype.  A dialog there would fire mid-edit.
   if Trim(edtRotatorName.Text) <> '' then
      begin
      r.Name := Trim(edtRotatorName.Text);
      end;

   // STORE THE ID, SHOW THE DISPLAY NAME.  The id is what the registry and the
   // JSON use, and it survives a display name being reworded or translated.
   // The row carries it (FillRotatorTypeCombo).
   if cbxRotatorType.ItemIndex >= 0 then
      begin
      r.RotatorId := SelectedTag(cbxRotatorType);
      end;

   if cbxRotatorPort.ItemIndex >= 0 then
      begin
      // The TAG, never the caption -- see LoadRotatorList.
      r.ControlPort := SelectedTag(cbxRotatorPort);
      end;

   if TryStrToInt(Trim(edtRotatorBaud.Text), n) then
      begin
      r.BaudRate := n;
      end
   else
      begin
      r.BaudRate := 0;
      end;

   r.IPAddress := Trim(edtRotatorIP.Text);
   if TryStrToInt(Trim(edtRotatorUDP.Text), n) then
      begin
      r.UDPPort := n;
      end
   else
      begin
      r.UDPPort := 0;
      end;

   r.TCPPort := ReadRotatorTcpPort(edtRotatorTCP.Text);

   // The row follows the edit -- see CaptureSelectedCluster for why this is
   // ListItems[].Text and not a rebuild.
   ShowRotatorRow(lstRotators.ItemIndex, r);
   Dirty := True;
end;

procedure TPrefsForm.lstRotatorsChange(Sender: TObject; User: boolean);
begin
   ShowSelectedRotator;
end;

procedure TPrefsForm.cbxRotatorTypeChange(Sender: TObject);
begin
   CaptureSelectedRotator;
   // Re-shown, not merely captured: changing the type changes WHICH FIELDS
   // APPLY, and the driver is what says so.
   ShowSelectedRotator;
end;

procedure TPrefsForm.cbxRotatorPortChange(Sender: TObject);
begin
   CaptureSelectedRotator;
end;

procedure TPrefsForm.edtRotatorNameChange(Sender: TObject);
begin
   CaptureSelectedRotator;
end;

procedure TPrefsForm.edtRotatorBaudChange(Sender: TObject);
begin
   CaptureSelectedRotator;
end;

procedure TPrefsForm.CancelRotatorFind;
begin
   if FRotatorFinder <> nil then
      begin
      FRotatorFinder.Cancel;
      end;
end;

function TPrefsForm.LiveRotatorsReadyToSave(out aError: string): boolean;
var
   i, baud: integer;
   rotator: TRotatorDefinition;
begin
   aError := '';
   Result := True;
   if (FStore.RotatorCount = 0) or
      (LiveRotatorEndpointKey(FStore) = FSavedRotatorEndpoint) then
      begin
      Exit;
      end;

   for i := 0 to FStore.RotatorCount - 1 do
      begin
      rotator := FStore.Rotator(i);
      // Only a rotator that will turn (RotatorIsLive) is held to its endpoint.
      if not FStore.RotatorIsLive(rotator) then
         begin
         Continue;
         end;
      if (RotatorTransportFor(rotator.RotatorId, baud) <> rotTCP) or
         RotatorTcpEndpointIsValid(rotator.IPAddress, rotator.TCPPort) then
         begin
         Continue;
         end;

      SelectPage(NAV_ROTATORS);
      lstRotators.ItemIndex := i;
      ShowSelectedRotator;
      if Trim(rotator.IPAddress) = '' then
         begin
         aError := SRotatorTCPNeedsHost;
         end
      else
         begin
         aError := SRotatorTCPPortBad;
         end;
      Result := False;
      Exit;
      end;
end;

procedure TPrefsForm.UseFoundRotator(const aHost: string; aPort: integer);
begin
   BeginLoading;
   try
      edtRotatorIP.Text := LclText(aHost);
      edtRotatorTCP.Text := IntToStr(aPort);
   finally
      EndLoading;
   end;
   CaptureSelectedRotator;
end;

procedure TPrefsForm.RotatorEndpointChange(Sender: TObject);
begin
   CancelRotatorFind;
   CaptureSelectedRotator;
end;

procedure TPrefsForm.edtRotatorUDPChange(Sender: TObject);
begin
   CaptureSelectedRotator;
end;

procedure TPrefsForm.btnAddRotatorClick(Sender: TObject);
var
   r: TRotatorDefinition;
   ids: TArray<string>;
begin
   r := TRotatorDefinition.Create;
   // The name the setup wizard starts from too (uAppStrings), so the two agree.
   r.Name := FStore.UniqueRotatorName(SDefaultRotatorName);

   // Defaults to the first registered driver rather than to nothing: a rotator
   // with no type is not something the operator asked for, and an empty combo
   // invites them to believe one is optional.
   ids := RegisteredRotatorIds;
   if Length(ids) > 0 then
      begin
      r.RotatorId := ids[0];
      end;
   r.ControlPort := PORT_NONE;

   if not FStore.AddRotator(r) then
      begin
      // AddRotator does NOT free on refusal -- the caller still owns it, which
      // is what stops a rejected add becoming a double free.
      r.Free;
      Exit;
      end;

   LoadRotatorList;
   lstRotators.ItemIndex := FStore.RotatorCount - 1;
   ShowSelectedRotator;
end;

procedure TPrefsForm.btnRemoveRotatorClick(Sender: TObject);
var
   i: integer;
begin
   i := lstRotators.ItemIndex;
   if (i < 0) or (i >= FStore.RotatorCount) then
      begin
      Exit;
      end;

   if MessageDlg(Format(TC_REMOVEROTATORS, [FStore.Rotator(i).Name]),
                 TMsgDlgType.mtConfirmation,
                 [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
      begin
      Exit;
      end;

   FStore.DeleteRotator(i);
   LoadRotatorList;
end;

(* ------------------------------------------------------------ Antennas -----

  Hardware > Antennas.  An antenna carries its bands, its offset from the
  rotator's reading and its beamwidth.  The ONE rotator that turns it is chosen
  here ("Turned by") and kept on that rotator (TRotatorDefinition.AntennaIds);
  the store's DeleteAntenna takes a removed antenna off every rotator.  Every edit changes
  FStore, which Save writes and hands to ConfigureRotators. *)

(* THE LIST ROW: the name and the bands it serves, blank meaning every band --
  the same shape as RotatorRowText. *)
function AntennaRowText(const aAntenna: TAntennaDefinition): string;
var
   bands: string;
begin
   if Trim(aAntenna.Bands) = '' then
      begin
      bands := SAntennaAllBands;
      end
   else
      begin
      bands := aAntenna.Bands;
      end;

   Result := Format('%s  -  %s', [aAntenna.Name, bands]);
end;

procedure TPrefsForm.LoadAntennaList;
var
   i, keep: integer;
begin
   keep := lstAntennas.ItemIndex;
   lstAntennas.Items.BeginUpdate;
   try
      ClearListItems(lstAntennas);
      for i := 0 to FStore.AntennaCount - 1 do
         begin
         lstAntennas.Items.Add(LclText(AntennaRowText(FStore.Antenna(i))));
         end;
   finally
      lstAntennas.Items.EndUpdate;
   end;

   // The row that was selected stays selected; after a removal of the last row
   // the one above it is, and a list opened fresh starts on its first row.
   if keep >= lstAntennas.Items.Count then
      begin
      keep := lstAntennas.Items.Count - 1;
      end;
   if (keep < 0) and (lstAntennas.Items.Count > 0) then
      begin
      keep := 0;
      end;
   lstAntennas.ItemIndex := keep;
   ShowSelectedAntenna;
end;

procedure TPrefsForm.ShowSelectedAntenna;
var
   a: TAntennaDefinition;
   selected: boolean;
begin
   selected := (lstAntennas.ItemIndex >= 0) and
               (lstAntennas.ItemIndex < FStore.AntennaCount);
   BeginLoading;
   try
      if selected then
         begin
         a := FStore.Antenna(lstAntennas.ItemIndex);
         edtAntennaName.Text   := LclText(a.Name);
         edtAntennaBands.Text  := LclText(a.Bands);
         edtAntennaOffset.Text := IntToStr(a.OffsetDegrees);
         // Blank rather than 0: 0 means "not stated", not a beam 0 degrees wide.
         if a.BeamwidthDegrees > 0 then
            begin
            edtAntennaBeamwidth.Text := IntToStr(a.BeamwidthDegrees);
            end
         else
            begin
            edtAntennaBeamwidth.Text := '';
            end;
         end
      else
         begin
         edtAntennaName.Text      := '';
         edtAntennaBands.Text     := '';
         edtAntennaOffset.Text    := '';
         edtAntennaBeamwidth.Text := '';
         end;
      LoadAntennaRotators;
   finally
      EndLoading;
   end;

   // NOTHING SELECTED MEANS NOTHING TO EDIT -- the rule ShowSelectedRotator
   // states: a box that takes typing and discards it is worse than one that
   // refuses it.  Add... is what creates something to edit.
   edtAntennaName.Enabled      := selected;
   edtAntennaBands.Enabled     := selected;
   edtAntennaOffset.Enabled    := selected;
   edtAntennaBeamwidth.Enabled := selected;
   cbxAntennaRotator.Enabled   := selected;
   btnRemoveAntenna.Enabled    := selected;
end;

(* "(NONE)", THEN EVERY ROTATOR BY NAME; THE ONE THAT TURNS THE SELECTED ANTENNA
  IS SHOWN.  One antenna has one rotator (NY4I, 2026-12-07), so this is a
  drop-down, not a check list.  Each row's tag is the rotator's NAME (the store
  keys rotators by name, IndexOfRotator); the "(none)" row's tag is ''.  Rebuilt
  whenever the page is shown or the selection moves, because rotators may have
  been added or renamed on the Rotators page.  Callers hold BeginLoading: setting
  the selection can raise OnChange. *)
procedure TPrefsForm.LoadAntennaRotators;
var
   i: integer;
   a: TAntennaDefinition;
   turnedBy: TRotatorDefinition;
begin
   a := nil;
   if (lstAntennas.ItemIndex >= 0) and (lstAntennas.ItemIndex < FStore.AntennaCount) then
      begin
      a := FStore.Antenna(lstAntennas.ItemIndex);
      end;

   cbxAntennaRotator.Items.BeginUpdate;
   try
      ClearComboItems(cbxAntennaRotator);
      AddComboItem(cbxAntennaRotator, TC_PREFS_NONE, '');
      for i := 0 to FStore.RotatorCount - 1 do
         begin
         AddComboItem(cbxAntennaRotator, FStore.Rotator(i).Name, FStore.Rotator(i).Name);
         end;
   finally
      cbxAntennaRotator.Items.EndUpdate;
   end;

   turnedBy := nil;
   if a <> nil then
      begin
      turnedBy := FStore.RotatorForAntenna(a.Id);
      end;
   if turnedBy <> nil then
      begin
      SelectByTag(cbxAntennaRotator, turnedBy.Name);
      end
   else
      begin
      cbxAntennaRotator.ItemIndex := 0;
      end;
end;

procedure TPrefsForm.CaptureSelectedAntenna;
var
   a: TAntennaDefinition;
   wanted: string;
   other, n: integer;
begin
   if Loading then
      begin
      Exit;
      end;
   if (lstAntennas.ItemIndex < 0) or (lstAntennas.ItemIndex >= FStore.AntennaCount) then
      begin
      Exit;
      end;

   a := FStore.Antenna(lstAntennas.ItemIndex);

   // A blank name keeps the old one (this runs on every keystroke -- see
   // CaptureSelectedRotator), and so does a name another antenna already has:
   // the store refuses a duplicate when it LOADS, so saving one would lose an
   // antenna at the next start.
   wanted := Trim(edtAntennaName.Text);
   other := FStore.IndexOfAntenna(wanted);
   if (wanted <> '') and ((other < 0) or (other = lstAntennas.ItemIndex)) then
      begin
      a.Name := wanted;
      end;

   a.Bands := Trim(edtAntennaBands.Text);

   // Kept within one turn but with its sign: the controller's NormalizeDegrees
   // takes either, and -90 typed should not come back as 270.  Not written back
   // into the box, because this runs on every keystroke.
   if TryStrToInt(Trim(edtAntennaOffset.Text), n) then
      begin
      a.OffsetDegrees := n mod 360;
      end
   else
      begin
      a.OffsetDegrees := 0;
      end;

   // 0 is "not stated"; so is anything that is not a width a beam can have.
   if TryStrToInt(Trim(edtAntennaBeamwidth.Text), n) and (n > 0) and (n <= 360) then
      begin
      a.BeamwidthDegrees := n;
      end
   else
      begin
      a.BeamwidthDegrees := 0;
      end;

   SetListItemText(lstAntennas, lstAntennas.ItemIndex, AntennaRowText(a));
   ShowAllRotatorRows;   // a rotator's row names this antenna
   Dirty := True;
end;

procedure TPrefsForm.lstAntennasChange(Sender: TObject; User: boolean);
begin
   ShowSelectedAntenna;
end;

procedure TPrefsForm.AntennaFieldChange(Sender: TObject);
begin
   CaptureSelectedAntenna;
end;

procedure TPrefsForm.btnAddAntennaClick(Sender: TObject);
var
   a: TAntennaDefinition;
begin
   a := TAntennaDefinition.Create;
   a.Name := FStore.UniqueAntennaName(SDefaultAntennaName);
   if not FStore.AddAntenna(a) then
      begin
      // AddAntenna does NOT free on refusal -- the caller still owns it.
      a.Free;
      Exit;
      end;

   LoadAntennaList;
   lstAntennas.ItemIndex := FStore.AntennaCount - 1;
   ShowSelectedAntenna;
   Dirty := True;
end;

procedure TPrefsForm.btnRemoveAntennaClick(Sender: TObject);
var
   i: integer;
begin
   i := lstAntennas.ItemIndex;
   if (i < 0) or (i >= FStore.AntennaCount) then
      begin
      Exit;
      end;

   if MessageDlg(Format(SRemoveAntennaConfirm, [FStore.Antenna(i).Name]),
                 TMsgDlgType.mtConfirmation,
                 [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
      begin
      Exit;
      end;

   // The store also takes it off every rotator, so no rotator names an
   // antenna that is gone.
   FStore.DeleteAntenna(i);
   LoadAntennaList;
   ShowAllRotatorRows;   // no rotator's row may still name it
   Dirty := True;
end;

(* THE OPERATOR CHOSE WHICH ROTATOR TURNS THE SELECTED ANTENNA, or "(none)".
  AssignAntennaToRotator takes it off every other rotator, so an antenna is never
  turned by two. *)
procedure TPrefsForm.cbxAntennaRotatorChange(Sender: TObject);
var
   a: TAntennaDefinition;
   wanted: string;
   r: integer;
   rot: TRotatorDefinition;
begin
   if Loading then
      begin
      Exit;
      end;
   if (lstAntennas.ItemIndex < 0) or (lstAntennas.ItemIndex >= FStore.AntennaCount) then
      begin
      Exit;
      end;

   rot := nil;
   wanted := SelectedTag(cbxAntennaRotator);
   if wanted <> '' then
      begin
      // A rotator renamed or removed since the list was filled: show the list
      // again rather than hand the antenna to the wrong rotator.
      r := FStore.IndexOfRotator(wanted);
      if r < 0 then
         begin
         BeginLoading;
         try
            LoadAntennaRotators;
         finally
            EndLoading;
         end;
         Exit;
         end;
      rot := FStore.Rotator(r);
      end;

   a := FStore.Antenna(lstAntennas.ItemIndex);
   FStore.AssignAntennaToRotator(a.Id, rot);
   ShowAllRotatorRows;   // each rotator's row lists the antennas it turns
   Dirty := True;
end;

procedure TPrefsForm.LoadRemainingPanels;
begin
   // A DROP-DOWN, not a text box: SCP MINIMUM LETTERS is ckArray, a discrete
   // allow-list of (0, 3, 4, 5).  A text box would let the operator type 2 and
   // have it silently refused.  The list comes from the table itself, so it
   // cannot drift from what CheckCommand will accept.
   FillFromAllowedValues(cbxSCPMinLetters, 'SCP MINIMUM LETTERS');
   edtSCPCountry.Text    := CommandText('SCP COUNTRY STRING');

   edtNetAddress.Text    := CommandText('SERVER ADDRESS');
   edtNetPort.Text       := CommandText('SERVER PORT');
   edtNetPassword.Text   := CommandText('SERVER PASSWORD');
   (* Converted explicitly: the LCL's Text is UTF-8, and an implicit narrowing
     here is one more than the build's ratcheted ceiling allows. *)
   edtNetTailcat.Text    := LclText(CommandText('SERVER TAILCAT ADDRESS'));
   edtNetComputerID.Text := CommandText('COMPUTER ID');
   chkNetAutoSync.Checked := CommandBool('SERVER AUTO SYNCHRONIZE LOG ON CONNECT');
   chkNetUseTailcat.Checked := CommandBool('SERVER USE TAILCAT');

   ShowChosenFont(CommandText('MAIN FONT'), CommandBool('BOLD FONT'));
   LoadSpinFromCommand(spnFontSize, 'FONT SIZE');

   edtBackupEvery.Text := CommandText('BACKUP LOG FREQUENCY');
   (* BACKUP DESTINATION, a FOLDER, since issue #98 step 2. The field kept
     its name (edtBackupFile) and its "Copy to:" label, which already said
     what it is now: where the backup is copied, the local one being written
     to the backup folder regardless. *)
   edtBackupFile.Text  := CommandText('BACKUP DESTINATION');
end;

procedure TPrefsForm.SaveRemainingPanels;
begin
   if cbxSCPMinLetters.ItemIndex >= 0 then
      begin
      ApplyIfChanged('SCP MINIMUM LETTERS',
                           cbxSCPMinLetters.Items[cbxSCPMinLetters.ItemIndex]);
      end;
   ApplyIfChanged('SCP COUNTRY STRING',  Trim(edtSCPCountry.Text));

   ApplyIfChanged('SERVER ADDRESS',  Trim(edtNetAddress.Text));
   ApplyIfChanged('SERVER PORT',     Trim(edtNetPort.Text));
   // NOT trimmed: a password may legitimately begin or end with a space, and
   // silently removing one turns "wrong password" into an unsolvable puzzle.
   ApplyIfChanged('SERVER PASSWORD', edtNetPassword.Text);
   // Trimmed: it is pasted, and a paste often brings a line end. The setter
   // trims as well; this keeps "changed?" honest.
   ApplyIfChanged('SERVER TAILCAT ADDRESS', Trim(edtNetTailcat.Text));
   ApplyIfChanged('COMPUTER ID',    Trim(edtNetComputerID.Text));
   SetCommandBool('SERVER AUTO SYNCHRONIZE LOG ON CONNECT', chkNetAutoSync.Checked);
   SetCommandBool('SERVER USE TAILCAT', chkNetUseTailcat.Checked);

   (* THE FONT IS READ FROM THE SUMMARY BOX'S OWN FONT, where ShowChosenFont
     put it -- the box's text is only its description. *)
   ApplyIfChanged('MAIN FONT', edtFontFace.Font.Name);
   SetCommandBool('BOLD FONT', fsBold in edtFontFace.Font.Style);
   ApplyIfChanged('FONT SIZE', IntToStr(spnFontSize.Value));

   ApplyIfChanged('BACKUP LOG FREQUENCY', Trim(edtBackupEvery.Text));
   (* A CHANGED FOLDER IS PROBED AT ONCE, off this thread: the property's
     setter raises the change and uSettingsEffects hands it to
     uBackupCopyService. The result arrives on the status line. *)
   (* AN UNCHANGED FOLDER IS TESTED AGAIN ON EVERY SAVE (issue 311): writing
     to it may have been denied since it was chosen -- NY4I canceled the
     folder chooser's permission prompt and nothing was said. A changed one is
     already tested by the change, so it is not tested twice. Off this
     thread; the result arrives on the status line. *)
   if LoadedValueIs('BACKUP DESTINATION', Trim(edtBackupFile.Text)) then
      begin
      BackupCopyRecheck;
      end;
   ApplyIfChanged('BACKUP DESTINATION', Trim(edtBackupFile.Text));
end;

procedure TPrefsForm.btnBrowseBackupClick(Sender: TObject);
var
   dlg: TSelectDirectoryDialog;
begin
   (* A FOLDER CHOOSER, NOT A SAVE DIALOG: BACKUP DESTINATION names a folder
     (issue #98 step 2). The LCL's own dialog, on every platform. *)
   dlg := TSelectDirectoryDialog.Create(nil);
   try
      dlg.Title := SBackupDestinationDialogTitle;
      if Trim(edtBackupFile.Text) <> '' then
         begin
         dlg.InitialDir := Trim(edtBackupFile.Text);
         end;
      if dlg.Execute then
         begin
         edtBackupFile.Text := dlg.FileName;
         end;
   finally
      dlg.Free;
   end;
end;

(* THE MAIN WINDOW'S FONT, SHOWN AND HELD BY ONE CONTROL (2026-11-21).

  MAIN FONT and BOLD FONT used to be a free-text box and a check box. They are
  one read-only box now, and the choice lives IN THE BOX'S OWN Font -- its
  Name and whether fsBold is in its Style -- which is what the save reads. So
  the box previews the typeface it names, and there is no field beside it to
  drift out of step. Its Text is only the description, 'Arial, Bold'.

  FONT SIZE IS NOT PART OF IT, and cannot be: it is a STEP, 0..2, added to the
  main window's text size (MainUnit: an element's height is ws - 2 + FONT
  SIZE), not a point size, so a size from the font dialog has nowhere to go.
  It keeps its own up/down box. *)
procedure TPrefsForm.ShowChosenFont(const aFace: string; const aBold: boolean);
begin
   edtFontFace.Font.Name := LclText(aFace);
   if aBold then
      begin
      edtFontFace.Font.Style := edtFontFace.Font.Style + [fsBold];
      edtFontFace.Text := LclText(aFace) + ', ' + SPrefsFontBold;
      end
   else
      begin
      edtFontFace.Font.Style := edtFontFace.Font.Style - [fsBold];
      edtFontFace.Text := LclText(aFace);
      end;
end;

(* AN UP/DOWN BOX FROM ITS COMMAND, CLAMPED TO THE BOX'S OWN LIMITS. The
  .lfm's MinValue and MaxValue are the setting's range (TMainFontSize 0..2),
  so a value outside it -- a hand-edited tr4w.json --
  shows as the nearest legal one, and the save writes that. A value that is
  not a number keeps the box's designed value and says so. *)
procedure TPrefsForm.LoadSpinFromCommand(const aSpin: TSpinEdit; const aCommand: string);
var
   v: Longint;
   code: integer;
begin
   v := 0;
   code := 0;
   ValChecked(Trim(CommandText(aCommand)), v, code);
   if code <> 0 then
      begin
      logger.Warn('[Prefs] %s is not a number; showing %d',
                  [aCommand, aSpin.Value]);
      Exit;
      end;
   aSpin.Value := EnsureRange(v, aSpin.MinValue, aSpin.MaxValue);
end;

(* THE LCL'S FONT DIALOG, on every platform. It chooses the face and whether
  it is bold; nothing else it offers is stored.

  fdNoSizeSel hides the size list because FONT SIZE is a step set beside this
  button, not a point size (see ShowChosenFont). Win32 honours it
  (CF_NOSIZESEL); gtk2 and cocoa may still show a size, and it is ignored.
  fdForceFontExist: only an installed face can be chosen. *)
procedure TPrefsForm.btnChooseFontClick(Sender: TObject);
var
   dlg: TFontDialog;
begin
   dlg := TFontDialog.Create(nil);
   try
      dlg.Options    := [fdNoSizeSel, fdForceFontExist];
      dlg.Font.Name  := edtFontFace.Font.Name;
      dlg.Font.Style := edtFontFace.Font.Style * [fsBold];
      if dlg.Execute then
         begin
         (* The box's Text changes with it, and its OnChange marks the page
           dirty -- the same as typing in any other box. *)
         ShowChosenFont(dlg.Font.Name, fsBold in dlg.Font.Style);
         end;
   finally
      dlg.Free;
   end;
end;

procedure TPrefsForm.LoadClusterPanels;
begin
   { Whether there is a server directory at all, said beside the drop-down.
     Here rather than in LoadClusterServerList because that one is deferred to
     the combo's OnEnter -- the operator would otherwise have to click the
     control to be told why it is empty. }
   ShowClusterDirectoryState;

   // TELNET SERVER is no longer edited directly -- it is a rendering of
   // whichever cluster is active, written in SaveClusterPanels.

   edtBandMapDecay.Text := CommandText('BAND MAP DECAY TIME');
   edtBandMapGuard.Text := CommandText('BAND MAP GUARD BAND');
   edtBandMapLimit.Text := CommandText('BAND MAP DISPLAY LIMIT');

   chkBandMapDupes.Checked      := CommandBool('BAND MAP DUPE DISPLAY');
   chkBandMapMultsOnly.Checked  := CommandBool('BAND MAP MULTS ONLY');
   chkBandMapAllBands.Checked   := CommandBool('BAND MAP ALL BANDS');
   chkBandMapAllModes.Checked   := CommandBool('BAND MAP ALL MODES');
   chkBandMapCQ.Checked         := CommandBool('BAND MAP DISPLAY CQ');
   chkBandMapCallWindow.Checked := CommandBool('BAND MAP CALL WINDOW ENABLE');
   chkBandMapSO2R.Checked       := CommandBool('BAND MAP SO2R DISPLAY');
   chkBandMapGHz.Checked        := CommandBool('BAND MAP DISPLAY GHZ');
   chkBandMapFilterDigital.Checked := CommandBool('BAND MAP FILTER OUT DIGITAL');
   chkBandMapCenterOnRadio.Checked := CommandBool('BAND MAP CENTER ON RADIO');
   chkBandMapSortByBeam.Checked    := CommandBool('BAND MAP SORT BY BEAM HEADING');
end;

procedure TPrefsForm.SaveClusterPanels;
begin
   // THE ACTIVE CLUSTER IS WHAT TELNET SERVER MEANS NOW.  The connect path
   // still reads that one global, so the library stays a library and the
   // legacy setting becomes a rendering of the operator's choice -- the same
   // relationship the [Radio] keys have with the radio library.  A cluster's
   // credentials go with it; only the server name has somewhere old to live.
   // ONE call, doing what startup does.  This used to render only the server,
   // so the login callsign, password and post-connect command were stored and
   // never reached the connect path -- and Preferences and startup rendered the
   // active cluster differently, which is the divergence this whole seam exists
   // to prevent.
   ApplyActiveCluster(FStore);

   { THE CLUSTER WINDOW'S DROP-DOWN IS REFRESHED IN SaveStore, NOT HERE, AND
     THE MOVE IS A FIX RATHER THAN A TIDY-UP.

     TelnetRefreshClusterList rebuilds the list by RE-READING the store FROM
     DISK (uTelnet.AddDefinedClustersToHostList opens RadioStoreFileName), and
     this routine always runs BEFORE SaveStore writes that file. So the rebuild
     saw the library as it was before the edit, every time.

     What an operator saw: adding their first cluster left the window's red
     "no DX clusters are defined yet" prompt on screen, because the count that
     decides it was taken from the pre-edit file. It corrected itself only when
     the window was next closed and reopened -- which looks exactly like a hint
     that is shown once and never withdrawn (NY4I, screenshot, 2026-09-21).

     It now runs where the rest of "this must take effect with the file" runs,
     immediately after SaveConfig. }

   ApplyIfChanged('BAND MAP DECAY TIME',    Trim(edtBandMapDecay.Text));
   ApplyIfChanged('BAND MAP GUARD BAND',    Trim(edtBandMapGuard.Text));
   ApplyIfChanged('BAND MAP DISPLAY LIMIT', Trim(edtBandMapLimit.Text));

   SetCommandBool('BAND MAP DUPE DISPLAY',       chkBandMapDupes.Checked);
   SetCommandBool('BAND MAP MULTS ONLY',         chkBandMapMultsOnly.Checked);
   SetCommandBool('BAND MAP ALL BANDS',          chkBandMapAllBands.Checked);
   SetCommandBool('BAND MAP ALL MODES',          chkBandMapAllModes.Checked);
   SetCommandBool('BAND MAP DISPLAY CQ',         chkBandMapCQ.Checked);
   SetCommandBool('BAND MAP CALL WINDOW ENABLE', chkBandMapCallWindow.Checked);
   SetCommandBool('BAND MAP SO2R DISPLAY',       chkBandMapSO2R.Checked);
   SetCommandBool('BAND MAP DISPLAY GHZ',        chkBandMapGHz.Checked);
   SetCommandBool('BAND MAP FILTER OUT DIGITAL', chkBandMapFilterDigital.Checked);
   SetCommandBool('BAND MAP CENTER ON RADIO',    chkBandMapCenterOnRadio.Checked);
   SetCommandBool('BAND MAP SORT BY BEAM HEADING', chkBandMapSortByBeam.Checked);
end;

procedure TPrefsForm.ExternalLoggersChanged(Sender: TObject);
begin
   Dirty := True;
   lblLoggerStatus.Caption := UTF8Encode(SLoggerGridChanged);
end;

procedure TPrefsForm.ShowExternalLoggerGrid;
begin
   (* The definition library replaces the single-logger controls. *)
   cbxLoggerType.Visible := False;
   lblLoggerType.Visible := False;
   chkLoggerEnabled.Visible := False;
   edtLoggerAddress.Visible := False;
   lblLoggerAddress.Visible := False;
   edtLoggerPort.Visible := False;
   lblLoggerPort.Visible := False;
   lblLoggerRestart.Visible := False;
   grdExternalLoggers.Visible := True;
   btnAddExternalLogger.Top := 280;
   lblLoggerStatus.Top := 330;
   lblLoggerStatus.Caption := UTF8Encode(SLoggerGridHint);
   EnsureLoggerGrid;
   FLoggerGrid.Refresh;
end;

procedure TPrefsForm.EnsureLoggerGrid;
begin
   if FLoggerGrid = nil then
      begin
      FLoggerGrid := TExternalLoggerGrid.Create(Self, grdExternalLoggers);
      FLoggerGrid.OnChanged := ExternalLoggersChanged;
      FLoggerGrid.OnQueryState := QueryLoggerState;
      btnAddExternalLogger.Caption := UTF8Encode(SLoggerGridAdd);
      (* The widths dragged last time (issue 234). Once, at creation: the
         grid lives as long as this form, so a later Refresh keeps whatever
         the operator has dragged since. *)
      FLoggerGrid.RestoreColumnWidths;
      end;
   (* FStore is long-lived, but bind on every use so the grid can never edit a
      configuration that was replaced under it. *)
   FLoggerGrid.Bind(FStore.ExternalLoggers);
end;

(* The running program's answer for one destination (issue 226). The service
   is the composite started at launch, so it knows nothing of an edit made in
   this dialog: a destination it does not run is reported as unknown, which
   the grid shows as "Applies on Save". The counts are a status read, never a
   reason to fail: with no log open, or on any error, they are zero. *)
function TPrefsForm.QueryLoggerState(const aDeliveryId: string;
   out aSnapshot: TExternalLoggerSnapshot; out aCounts: TDeliveryCounts): boolean;
begin
   (* ONE IMPLEMENTATION, shared with the standalone External loggers window. *)
   Result := QueryExternalLoggerState(aDeliveryId, aSnapshot, aCounts);
end;

procedure TPrefsForm.LoadExternalSoftwarePanels;
var
   loggerToken, storedLoggerType: string;
   deliveryCounts: TDeliveryCounts;
begin
   (* The designed text, kept the first time so a later status can be undone. *)
   if FLoggerLegacyStatus = '' then
      begin
      FLoggerLegacyStatus := UTF8Decode(lblLoggerStatus.Caption);
      end;
   { DXLab SpotCollector. LOADED AND SAVED HERE because the control lives on the
     DXLab page -- it was read by LoadClusterPanels while sitting on the DX
     Cluster page, which is how a control and the code that fills it come to
     disagree about which page they are on. }
   chkSpotCollector.Checked     := CommandBool('SPOT COLLECTOR ENABLED');

   chkWSJTXEnabled.Checked      := CommandBool('WSJT-X ENABLED');
   chkWSJTXRadioControl.Checked := CommandBool('WSJT-X RADIO CONTROL ENABLED');
   chkWSJTXHighlights.Checked   := CommandBool('WSJT-X SEND HIGHLIGHTS');
   edtWSJTXPort.Text      := CommandText('WSJT-X BROADCAST PORT');
   edtWSJTXMulticast.Text := CommandText('WSJT-X MULTICAST GROUP');

   // Filled from ExternalLoggerTypeSA, the same array CFGCA matches against --
   // not typed into the designer, where it would be a second copy that keeps
   // working while it drifts.  A populated combo also bakes itself into the
   // .fmx resource, which is how such a copy becomes permanent.
   storedLoggerType := UpperCase(Trim(CommandText('EXTERNAL LOGGER')));
   cbxLoggerType.OnChange := nil;
   cbxLoggerType.Items.BeginUpdate;
   try
      cbxLoggerType.Clear;
      for loggerToken in Settings.AllowedValuesForCommand('EXTERNAL LOGGER') do
         begin
         (* WRL is set up through Add logger (its key and logbook are chosen in
            the editor); this single-logger list offers it only when it is
            already the stored type, so that value still shows. *)
         if (loggerToken <> 'WRL') or (loggerToken = storedLoggerType) then
            begin
            cbxLoggerType.Items.Add(loggerToken);
            end;
         end;
   finally
      cbxLoggerType.Items.EndUpdate;
   end;
   cbxLoggerType.ItemIndex := cbxLoggerType.Items.IndexOf(storedLoggerType);
   cbxLoggerType.OnChange := LoggerTypeChanged;
   UpdateLoggerControls;

   chkLoggerEnabled.Checked := CommandBool('EXTERNAL LOGGER ENABLED');
   edtLoggerAddress.Text := CommandText('EXTERNAL LOGGER ADDRESS');
   edtLoggerPort.Text    := CommandText('EXTERNAL LOGGER PORT');
   if Settings.ExternalLogger.LoggerType = 'WRL' then
      begin
      lblLoggerStatus.Caption := SWRLStatusUnavailable;
      if LogStoreRepository <> nil then
         begin
         try
            deliveryCounts := ExternalDeliveryCounts(LogStoreRepository.Database.FileName, 'WRL');
            lblLoggerStatus.Caption := Format(SWRLSummary, [deliveryCounts.Pending,
               deliveryCounts.InFlight, deliveryCounts.Synced, deliveryCounts.Uncertain,
               deliveryCounts.Failed]);
         except
            on E: Exception do
               begin
               (* This is a status read, never a reason to disable logging. *)
               lblLoggerStatus.Caption := SWRLStatusUnavailable;
               end;
         end;
         end;
      end;

   if FStore.ExternalLoggers.Present then
      begin
      ShowExternalLoggerGrid;
      end;

   (* DIGITAL PROGRAM PATH, once MMTTY ENGINE (issue 460 stage 5).  The
     control keeps its designed name; the primary command name is what the
     tooltip help and the search index look up (no alias resolution). *)
   edtMMTTYEngine.Text   := CommandText('DIGITAL PROGRAM PATH');
end;

{ HARDWARE ROOT -- station-wide hardware.

  NY4I: the relay control port is per STATION, not per radio ("someone using an
  LPT port to handle switching external hardware"), so it belongs here rather
  than on a radio. Anything targeting a Radio1/Radio2 variable belongs on the
  radio form instead -- that is the rule this panel exists to respect. }
(* THE PARALLEL-PORT HALF OF THIS PANEL IS GONE, 2026-09-13.

  Four LPT port combos and the USE CONTROL PORT placeholder stood here. NY4I
  had already written the open question into that placeholder -- "whether TR4W
  supports LPT ports at all in 2026" -- and answered it: remove them.

  The YCCC box is what remains, and it is what provides the capabilities the
  LPT wiring used to: radio switching and stereo control over OTRSP. *)
procedure TPrefsForm.LoadHardwarePanel;
begin
   if chkYCCCSO2R = nil then
      begin
      Exit;
      end;

   chkYCCCSO2R.Checked := CommandBool('YCCC SO2R ENABLE');
   LoadHeadphones;
end;

(* THE BOX KEEPS THESE, so they are read from it and are not in tr4w.json. *)
procedure TPrefsForm.LoadHeadphones;
var
   status: TYCCCStatus;
begin
   grpHeadphones.Caption := UTF8Encode(SYCCCHeadphones);
   rbHeadphonesNormal.Caption := UTF8Encode(SYCCCHeadphonesNormal);
   rbHeadphonesNormal.Hint := UTF8Encode(SYCCCNormalHint);
   rbHeadphonesSymmetric.Caption := UTF8Encode(SYCCCHeadphonesSymmetric);
   rbHeadphonesSymmetric.Hint := UTF8Encode(SYCCCSymmetricHint);
   rbHeadphonesSpatial.Caption := UTF8Encode(SYCCCHeadphonesSpatial);
   rbHeadphonesSpatial.Hint := UTF8Encode(SYCCCSpatialHint);
   chkBlend.Caption := UTF8Encode(SYCCCHeadphonesBlend);
   chkBlend.Hint := UTF8Encode(SYCCCBlendHint);
   spnBlend.Hint := chkBlend.Hint;
   lblHeadphonesNoBox.Caption := UTF8Encode(SYCCCHeadphonesNoBox);
   chkLatch.Caption := UTF8Encode(SYCCCLatch);
   chkLatch.Hint := UTF8Encode(SYCCCLatchHint);
   chkSplitStereo.Caption := UTF8Encode(SYCCCSplitStereo);
   chkSplitStereo.Hint := UTF8Encode(SYCCCSplitStereoHint);
   (* These two are TR4W's own, box or no box. *)
   chkLatch.Checked := CommandBool('YCCC HEADPHONE LATCH');
   chkSplitStereo.Checked := CommandBool('YCCC SPLIT STEREO');

   status := TYCCCStatus.Create;
   try
      YCCCReadStatus(status);
      rbHeadphonesNormal.Checked    := status.HeadphonesKnown and (status.Headphones = yhNormal);
      rbHeadphonesSymmetric.Checked := status.HeadphonesKnown and (status.Headphones = yhSymmetric);
      rbHeadphonesSpatial.Checked   := status.HeadphonesKnown and (status.Headphones = yhSpatial);
      chkBlend.Checked := status.HeadphonesKnown and status.Blend;
      spnBlend.Value := status.BlendAmount;
      rbHeadphonesNormal.Enabled    := status.HeadphonesKnown;
      rbHeadphonesSymmetric.Enabled := status.HeadphonesKnown;
      rbHeadphonesSpatial.Enabled   := status.HeadphonesKnown;
      chkBlend.Enabled := status.HeadphonesKnown;
      spnBlend.Enabled := status.HeadphonesKnown;
      lblHeadphonesNoBox.Visible := not status.HeadphonesKnown;
      FHeadphonesLoaded := HeadphonesShown;
   finally
      status.Free;
   end;
end;

(* Symmetric has no stereo. *)
procedure TPrefsForm.HeadphoneModeChange(Sender: TObject);
begin
   chkSplitStereo.Enabled := not rbHeadphonesSymmetric.Checked;
end;

function TPrefsForm.HeadphonesShown: string;
begin
   Result := UnicodeFormat('%d %d %d %d', [Ord(rbHeadphonesSymmetric.Checked),
                           Ord(rbHeadphonesSpatial.Checked), Ord(chkBlend.Checked),
                           spnBlend.Value]);
end;

(* Only an edit made here is written: a function key may have changed the box since. *)
procedure TPrefsForm.SaveHeadphones;
var
   mode: TYCCCHeadphones;
begin
   if (not chkBlend.Enabled) or (HeadphonesShown = FHeadphonesLoaded) then
      begin
      Exit;
      end;
   mode := yhNormal;
   if rbHeadphonesSymmetric.Checked then
      begin
      mode := yhSymmetric;
      end
   else if rbHeadphonesSpatial.Checked then
      begin
      mode := yhSpatial;
      end;
   if YCCCSetHeadphones(mode, chkBlend.Checked, Byte(spnBlend.Value)) then
      begin
      FHeadphonesLoaded := HeadphonesShown;
      end
   else
      begin
      FPagesRefused := FPagesRefused + SYCCCHeadphonesNotKnown + sLineBreak;
      if FFirstRefusedOnPage = nil then
         begin
         FFirstRefusedOnPage := chkBlend;
         end;
      end;
end;

procedure TPrefsForm.SaveHardwarePanel;
begin
   SetCommandBool('YCCC SO2R ENABLE', chkYCCCSO2R.Checked);
   SetCommandBool('YCCC HEADPHONE LATCH', chkLatch.Checked);
   SetCommandBool('YCCC SPLIT STEREO', chkSplitStereo.Checked);
   SaveHeadphones;
end;

procedure TPrefsForm.SaveExternalSoftwarePanels;
begin
   SetCommandBool('SPOT COLLECTOR ENABLED',       chkSpotCollector.Checked);
   SetCommandBool('WSJT-X ENABLED',               chkWSJTXEnabled.Checked);
   SetCommandBool('WSJT-X RADIO CONTROL ENABLED', chkWSJTXRadioControl.Checked);
   SetCommandBool('WSJT-X SEND HIGHLIGHTS',       chkWSJTXHighlights.Checked);
   ApplyIfChanged('WSJT-X BROADCAST PORT',  Trim(edtWSJTXPort.Text));
   ApplyIfChanged('WSJT-X MULTICAST GROUP', Trim(edtWSJTXMulticast.Text));

   if not FStore.ExternalLoggers.Present then
      begin
      if cbxLoggerType.ItemIndex >= 0 then
         begin
         ApplyIfChanged('EXTERNAL LOGGER',
            cbxLoggerType.Items[cbxLoggerType.ItemIndex]);
         end;
      SetCommandBool('EXTERNAL LOGGER ENABLED', chkLoggerEnabled.Checked);
      ApplyIfChanged('EXTERNAL LOGGER ADDRESS', Trim(edtLoggerAddress.Text));
      ApplyIfChanged('EXTERNAL LOGGER PORT', Trim(edtLoggerPort.Text));
      end;

   ApplyIfChanged('DIGITAL PROGRAM PATH', Trim(edtMMTTYEngine.Text));
end;

procedure TPrefsForm.AddExternalLoggerClick(Sender: TObject);
begin
   EnsureLoggerGrid;
   if FLoggerGrid.AddLogger and FStore.ExternalLoggers.Present then
      begin
      ShowExternalLoggerGrid;
      lblLoggerStatus.Caption := UTF8Encode(SLoggerGridChanged);
      end;
end;

procedure TPrefsForm.LoggerTypeChanged(Sender: TObject);
begin
   UpdateLoggerControls;
end;

procedure TPrefsForm.UpdateLoggerControls;
var
   isWRL: boolean;
begin
   isWRL := (cbxLoggerType.ItemIndex >= 0) and
      (cbxLoggerType.Items[cbxLoggerType.ItemIndex] = 'WRL');
   edtLoggerAddress.Visible := not isWRL;
   lblLoggerAddress.Visible := not isWRL;
   edtLoggerPort.Visible := not isWRL;
   lblLoggerPort.Visible := not isWRL;
   if not isWRL then
      begin
      lblLoggerStatus.Caption := UTF8Encode(FLoggerLegacyStatus);
      end;
end;

procedure TPrefsForm.btnBrowseMMTTYClick(Sender: TObject);
var
   picked: string;
begin
   (* DIGITAL PROGRAM PATH (issue 460 stage 5): MMTTY or fldigi, whichever
     DIGITAL ENGINE selects -- so the filter names neither first, and names
     no extension either: MMTTY.exe is Windows-only, and fldigi ships as
     fldigi.app on macOS, a bundle with no .exe to match (uPlatformProcess
     .ProgramFileDialogFilter is the platform's own answer). *)
   if BrowseForFile('Locate the digital program (MMTTY or fldigi)',
                    ProgramFileDialogFilter,
                    '', Trim(edtMMTTYEngine.Text), picked) then
      begin
      edtMMTTYEngine.Text := LclText(picked);
      end;
end;


procedure TPrefsForm.BrowseForFolder(const aEdit: TEdit; const aTitle: string);
var
   dlg: TSelectDirectoryDialog;
begin
   dlg := TSelectDirectoryDialog.Create(nil);
   try
      dlg.Title := aTitle;
      // START WHERE THE OPERATOR ALREADY IS. A relative folder ('DVK' is the
      // shipped default) expands against the program directory, which is what it
      // means at run time -- opening the picker at the current working directory
      // instead would send them somewhere the setting never referred to.
      if Trim(aEdit.Text) <> '' then
         begin
         dlg.InitialDir := ExpandFileName(Trim(aEdit.Text));
         end;
      if dlg.Execute then
         begin
         aEdit.Text := dlg.FileName;
         end;
   finally
      dlg.Free;
   end;
end;

(* THE ONE FILE PICKER on this form -- the MMTTY engine, the DVK recorder and
  the generated file rows. True, aPicked holding the chosen path, when the
  operator chose one; the CALLER writes it, so a row can store something other
  than the full path (CALL HISTORY FILENAME stores a bare name). aStartFile
  pre-selects the current value; aInitialDir, when not '', is where the
  dialog opens. *)
function TPrefsForm.BrowseForFile(const aTitle, aFilter, aInitialDir,
                                  aStartFile: string; out aPicked: string): boolean;
var
   dlg: TOpenDialog;
begin
   Result  := False;
   aPicked := '';
   dlg := TOpenDialog.Create(nil);
   try
      dlg.Title  := LclText(aTitle);
      dlg.Filter := LclText(aFilter);
      if aInitialDir <> '' then
         begin
         dlg.InitialDir := LclText(aInitialDir);
         end;
      if aStartFile <> '' then
         begin
         dlg.FileName := LclText(aStartFile);
         end;
      if dlg.Execute then
         begin
         aPicked := dlg.FileName;
         Result  := True;
         end;
   finally
      dlg.Free;
   end;
end;

(* CALL HISTORY FILENAME'S Browse button (AddFileBrowseButton). Opens in the
  CallHistoryFiles folder, with the current value shown where the program
  would find it -- a bare name means nothing to the dialog -- and stores what
  CallHistoryNameToStore says: the bare name for a file the program will find
  by it, the full path otherwise. *)
procedure TPrefsForm.GeneratedCallHistoryBrowseClick(Sender: TObject);
var
   btn: TPrefsFileBrowseButton;
   current, picked: string;
begin
   if not (Sender is TPrefsFileBrowseButton) then
      begin
      Exit;
      end;
   btn := TPrefsFileBrowseButton(Sender);
   (* Only a file that is there: a name found nowhere would point the dialog
     into a folder that may not exist, so the folder decides instead. *)
   current := CallHistoryFilePath(Trim(btn.Edit.Text));
   if not FileExists(current) then
      begin
      current := '';
      end;
   if BrowseForFile(btn.DialogTitle,
                    'Call history (*.txt)|*.txt|All files (*.*)|*.*',
                    CallHistoryBrowseFolder,
                    current, picked) then
      begin
      btn.Edit.Text := LclText(CallHistoryNameToStore(picked));
      end;
end;

(* INITIAL EXCHANGE FILENAME'S Browse button: the full path picked. *)
procedure TPrefsForm.GeneratedInitialExchangeBrowseClick(Sender: TObject);
var
   btn: TPrefsFileBrowseButton;
   picked: string;
begin
   if not (Sender is TPrefsFileBrowseButton) then
      begin
      Exit;
      end;
   btn := TPrefsFileBrowseButton(Sender);
   if BrowseForFile(btn.DialogTitle,
                    'Initial exchange (*.ex)|*.ex|All files (*.*)|*.*',
                    '', Trim(btn.Edit.Text), picked) then
      begin
      btn.Edit.Text := LclText(picked);
      end;
end;

procedure TPrefsForm.btnBrowseDVKPathClick(Sender: TObject);
begin
   BrowseForFolder(edtDVKPath, 'Folder for DVK recordings');
end;

procedure TPrefsForm.btnBrowseDVKRecorderClick(Sender: TObject);
var
   picked: string;
begin
   // DLLs ARE OFFERED, and that is not a slip: NY4I's own station has
   // lame_enc.dll in this field. The recorder is whatever component does the
   // encoding, so a filter that showed only .exe would hide the working answer.
   if BrowseForFile('DVK recorder',
                    'Programs and encoders (*.exe;*.dll)|*.exe;*.dll|' +
                    'All files (*.*)|*.*',
                    '', Trim(edtDVKRecorder.Text), picked) then
      begin
      edtDVKRecorder.Text := LclText(picked);
      end;
end;

procedure TPrefsForm.LoadStationPanel;
var
   f: TStationField;
   c: ContinentType;
   fact: TStationFact;
   text: string;
   stated: boolean;
begin
   FZonesFollowing := [];
   if FStationShown = nil then
      begin
      FStationShown := TStationFactsShown.Create;
      end;
   btnContestValues.Caption := SPrefsContestValuesButton;

   for f in StationFields do
      begin
      // The STORE is the record now; CFGCA is where the value is applied.
      // Falling back to the live global covers the first run after upgrade,
      // when the store has nothing yet and the ini seeded the globals.
      //
      // THROUGH CommandText, SO THE SNAPSHOT HOLDS IT (issue 319). This read
      // StationCommandValue directly, so no Station row was in FLoaded and
      // ApplyIfChanged wrote EVERY row on any save. MY COUNTRY's displayed
      // value is often DERIVED, and writing it back latched it as STATED.
      text := CommandText(f.Command);
      (* THE ZONES ARE THE STATION'S, not what the open contest worked out
        (issue 530). MY CALL is the first field, so its box is filled. The
        snapshot holds "not stated", which is what a following box saves. *)
      if IsZoneField(f, fact) then
         begin
         text := StationZoneText(Settings, fact, edtMyCall.Text, stated);
         if not stated then
            begin
            Include(FZonesFollowing, fact);
            if FLoaded <> nil then
               begin
               FLoaded.Values[AnsiString(f.Command)] := AnsiString(UnstatedZone(fact));
               end;
            end;
         end;
      (* THE CONTEST'S VALUE WHERE IT STATES ONE (NY4I's bench, 2026-11-17):
        what the box shows is what the contest sends; FLoaded still holds the
        station's default, which is what ApplyIfChanged writes against. See
        uStationFactChange.TStationFactsShown. *)
      if Settings.StationFactOfCommand(f.Command, fact) then
         begin
         text := FStationShown.Take(Settings, fact, text);
         if FStationShown.ShowsContest(fact) then
            begin
            Exclude(FZonesFollowing, fact);
            end;
         end;
      SetStationFieldText(f, text);
      end;
   ShowStationContestNote;

   (* EVERY FIELD JUDGED AS LOADED, so a bad value the file holds is marked
     and named before anyone touches it (see the block above
     StationFieldExit). *)
   ShowStationProblem(StationFields, CheckAllStationFields(StationFields), False);

   // Continent is a ckList: the value is a SPELLING in ContinentTypeSA, and the
   // combo is filled from that array rather than typed into the designer, for
   // the same reason the log level is -- one vocabulary, no drift, and a new
   // continent would appear here for free.
   cbxMyContinent.Items.BeginUpdate;
   try
      cbxMyContinent.Clear;
      for c := Low(ContinentType) to High(ContinentType) do
         begin
         cbxMyContinent.Items.Add(string(AnsiString(ContinentTypeSA[c])));
         end;
   finally
      cbxMyContinent.Items.EndUpdate;
   end;
   cbxMyContinent.ItemIndex :=
      cbxMyContinent.Items.IndexOf(UpperCase(Trim(
         CommandText('MY CONTINENT'))));
end;

(* A license year as the two license-year questions show it: trimmed, or
  SLicenseYearNone for none. *)
function ShownLicenseYear(const aYear: string): string; forward;

procedure ReloadPreferencesStationPage;
begin
   if (gPrefsForm = nil) or gPrefsForm.Dirty then
      begin
      Exit;
      end;
   gPrefsForm.BeginLoading;
   try
      gPrefsForm.LoadStationPanel;
   finally
      gPrefsForm.EndLoading;
   end;
end;

procedure TPrefsForm.btnContestValuesClick(Sender: TObject);
begin
   (* The window is modal; on its save it reloads this page itself
     (ReloadPreferencesStationPage), unless the page has unsaved edits. *)
   ShowContestValues(cvoValues);
end;

procedure TPrefsForm.ShowStationContestNote;
var
   differing: TStationFacts;
   fact: TStationFact;
   defaults: string;
   stated: boolean;
begin
   differing := [];
   if FStationShown <> nil then
      begin
      differing := FStationShown.DifferingFromStation(Settings);
      end;
   lblStationContestNote.Visible := differing <> [];
   if differing = [] then
      begin
      Exit;
      end;

   defaults := '';
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if fact in differing then
         begin
         if defaults <> '' then
            begin
            defaults := defaults + '; ';
            end;
         defaults := defaults + UnicodeFormat(SStationContestNoteItem,
                        [StationFactCaption(fact),
                         ShownLicenseYear(StationValueShown(Settings, fact, stated))]);
         end;
      end;
   lblStationContestNote.Caption :=
      LclText(UnicodeFormat(SStationContestNote,
                            [ContestIdentity(Contest).DisplayName, defaults]));
end;

procedure TPrefsForm.ShowStationValuesInForce;
var
   f: TStationField;
   fact: TStationFact;
   typed, inForce: string;
begin
   if FStationShown = nil then
      begin
      Exit;
      end;
   BeginLoading;
   try
      for f in StationFields do
         begin
         if Settings.StationFactOfCommand(f.Command, fact) then
            begin
            typed := StationFieldText(f);
            inForce := FStationShown.Take(Settings, fact, typed);
            if inForce <> typed then
               begin
               SetStationFieldText(f, inForce);
               end;
            end
         (* A COUNTRY NOBODY STATED IS THE CALLSIGN'S (issue 533), and either may
           just have been saved. Through CommandText, so it is known as shown
           and the next Save does not make it the operator's. *)
         else if UnicodeSameText(f.Command, 'MY COUNTRY') and
                 (not Settings.My.CountryWasSet) then
            begin
            SetStationFieldText(f, CommandText(f.Command));
            end;
         end;
   finally
      EndLoading;
   end;
   FillFollowingZones;
   ShowStationContestNote;
end;

function ShownLicenseYear(const aYear: string): string;
begin
   if Trim(aYear) = '' then
      begin
      Result := SLicenseYearNone;
      end
   else
      begin
      Result := Trim(aYear);
      end;
end;

(* THE SCOPE QUESTION -- issue 300 for the license year, every station value
  the open contest uses since schema 9 phase 2 (the rule is
  uStationFactChange). ONE question per Save. Read by MODAL RESULT, never by
  button position (GTK orders the buttons differently; see
  uLogStore.AskAboutALockedLog). The station-only answer is the default for
  Enter AND Escape, and closing the box counts as it too. *)
function AskStationScope(const aTitle, aBody: string): TStationFactScope;
var
   answer: TModalResult;
begin
   answer := QuestionDlg(LclText(aTitle), LclText(aBody), mtConfirmation,
                         [mrYes, LclText(SLicenseYearScopeAlsoContest),
                          mrNo,  LclText(SLicenseYearScopeStationOnly),
                          'IsDefault', 'IsCancel'], 0);
   if answer = mrYes then
      begin
      Result := sfsAlsoContest;
      end
   else
      begin
      Result := sfsStationOnly;
      end;
end;

(* THE CORRECTION QUESTION -- asked after "Also this contest" when logged QSOs
  sent the old value(s) (StationCorrectionAsks). No is the default for Enter
  AND Escape: a QSO sent what it sent, so correcting is for a mistake only
  (NY4I, 2026-11-13). Plain Yes and No, so the LCL's own (translated) buttons
  and its default-button overload; anything but Yes, closing the box
  included, is No. *)
function AskStationCorrection(const aTitle, aBody: string): boolean;
begin
   Result := MessageDlg(LclText(aTitle), LclText(aBody),
                        mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0,
                        TMsgDlgBtn.mbNo) = mrYes;
end;

(* What the open contest uses of aFact now, as the questions show it: the
  license year AS SENT (aContestSentYear, 64 for a stated 1964); any other
  value as resolved. *)
function ContestShownValue(aBefore: TStationFactsBefore; aFact: TStationFact;
                           const aContestSentYear: string): string;
begin
   if aFact = sfLicenseYear then
      begin
      Result := ShownLicenseYear(aContestSentYear);
      end
   else
      begin
      Result := ShownLicenseYear(aBefore.Resolved(aFact));
      end;
end;

(* ASK WHICH, ONCE, FOR EVERY VALUE IN aAsked. The license year alone keeps
  its own words (issue 300); anything else is listed, one line each. *)
function AskScopeFor(aAsked: TStationFacts; aBefore: TStationFactsBefore;
                     const aContestName, aContestSentYear: string): TStationFactScope;
var
   fact: TStationFact;
   lines: string;
begin
   if aAsked = [sfLicenseYear] then
      begin
      Result := AskStationScope(SLicenseYearScopeTitle,
                                UnicodeFormat(SLicenseYearScopeBodyStored,
                                   [ShownLicenseYear(Settings.My.LicenseYear), aContestName,
                                    ShownLicenseYear(aContestSentYear)]) +
                                sLineBreak + sLineBreak + SStationScopeStationOnlyNote);
      Exit;
      end;

   lines := '';
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if fact in aAsked then
         begin
         if lines <> '' then
            begin
            lines := lines + sLineBreak;
            end;
         lines := lines + UnicodeFormat(SStationScopeLine,
                     [StationFactCaption(fact),
                      ShownLicenseYear(Settings.My.StationValue(fact)),
                      ContestShownValue(aBefore, fact, aContestSentYear)]);
         end;
      end;
   Result := AskStationScope(SStationScopeTitle,
                             UnicodeFormat(SStationScopeBody, [lines, aContestName]) +
                             sLineBreak + sLineBreak + SStationScopeStationOnlyNote);
end;

(* AFTER "ALSO THIS CONTEST": THE CORRECTION OF LOGGED QSOs, offered once for
  every value in aAsked whose old value logged QSOs sent -- the license year
  by its own rule (compared AS SENT), the rest by uStationFactChange. One
  question, one transaction (uLogStore.LogStoreCorrectSentStation). A failed
  write is logged and disables the store; nothing more is said here.

  A correction of a value scoring may read (state, section, grid, park,
  IOTA) changes what the rows score with, so the log is rescored after one,
  as Edit QSO rescores after every edit, and so after the license year, which
  KVP counts (issue 378). The six schema-9 values feed no scoring rule. *)
procedure OfferStationCorrections(aAsked: TStationFacts; aBefore: TStationFactsBefore;
                                  const aContestSentBefore: string);
var
   fact: TStationFact;
   year: TLicenseYearCorrection;
   correctYear: boolean;
   yearCount: integer;
   one: TStationFactCorrection;
   corrections: TStationFactCorrections;
   lines: string;
   rescore: boolean;
   answered: boolean;

   (* The new year as it is sent, though the open log may still send the old. *)
   function YearSentAtNextStart: string;
   begin
      Settings.My.BeginLookingPastHolds;
      try
         Result := SessionZoneTextSent(ContestIdentity(Contest));
      finally
         Settings.My.EndLookingPastHolds;
      end;
   end;

begin
   correctYear := False;
   yearCount := 0;
   year := Default(TLicenseYearCorrection);
   if sfLicenseYear in aAsked then
      begin
      if LicenseYearCorrectionOf(ContestReceivedYearKind(ContestIdentity(Contest)),
                                 aBefore.Sent(sfLicenseYear),
                                 Settings.My.ResolvedAtNextStart(sfLicenseYear),
                                 CurrentStation.CurrentYear, year) then
         begin
         yearCount := LogStoreCountQSOsSentYear(year.OldKnown, year.OldValue);
         correctYear := LicenseYearCorrectionAsks(lysAlsoContest, True, yearCount);
         end;
      end;

   corrections := nil;
   rescore := correctYear and StationFactFeedsScoring(sfLicenseYear);
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if (fact in aAsked) and
         StationFactCorrectionOf(fact, aBefore.Sent(fact),
                                 Settings.My.ResolvedAtNextStart(fact), one) then
         begin
         one.Count := LogStoreCountQSOsSentStationValue(one);
         if StationCorrectionAsks(sfsAlsoContest, True, one.Count) then
            begin
            SetLength(corrections, Length(corrections) + 1);
            corrections[High(corrections)] := one;
            if StationFactFeedsScoring(fact) then
               begin
               rescore := True;
               end;
            end;
         end;
      end;

   if (not correctYear) and (Length(corrections) = 0) then
      begin
      Exit;
      end;

   if Length(corrections) = 0 then
      begin
      (* The license year alone: its own words, as before. *)
      answered := AskStationCorrection(SLicenseYearCorrectTitle,
                     UnicodeFormat(SLicenseYearCorrectBody,
                        [yearCount, ShownLicenseYear(aContestSentBefore),
                         ShownLicenseYear(YearSentAtNextStart)]));
      end
   else
      begin
      lines := '';
      if correctYear then
         begin
         lines := UnicodeFormat(SStationCorrectLine,
                     [StationFactCaption(sfLicenseYear), yearCount,
                      ShownLicenseYear(aContestSentBefore),
                      ShownLicenseYear(YearSentAtNextStart)]);
         end;
      for one in corrections do
         begin
         if lines <> '' then
            begin
            lines := lines + sLineBreak;
            end;
         lines := lines + UnicodeFormat(SStationCorrectLine,
                     [StationFactCaption(one.Fact), one.Count,
                      ShownLicenseYear(UTF8Decode(one.OldText)),
                      ShownLicenseYear(UTF8Decode(one.NewText))]);
         end;
      answered := AskStationCorrection(SLicenseYearCorrectTitle,
                     UnicodeFormat(SStationCorrectBody, [lines]));
      end;

   if not answered then
      begin
      Exit;
      end;

   if (LogStoreCorrectSentStation(correctYear, year.OldKnown, year.OldValue,
                                  year.NewKnown, year.NewValue, corrections) > 0) and
      rescore then
      begin
      RescoreLog;
      end;
end;

function TPrefsForm.SaveStationPanel: boolean;
var
   f: TStationField;
   fields: TArray<TStationField>;
   first: integer;
   bad: string;
   callText: string;
   (* Issue 300, every station value since schema 9 phase 2: each value as it
     stood before the write -- the station's and what the open contest
     resolved to -- the license year the contest SENT, and the answer. *)
   before: TStationFactsBefore;
   contestSentBefore: string;
   asked: TStationFacts;
   shownChanged: TStationFacts;
   fact: TStationFact;
   scope: TStationFactScope;
begin
   Result := True;
   bad := '';

   (* NOTHING ON THE PAGE IS WRITTEN WHILE ANY FIELD IS WRONG -- every field,
     touched or not (see the block above StationFieldExit). Said on the line
     under the fields, no dialog; the save's gate (StationPageReadyToSave) has
     asked already and moves the focus. *)
   fields := StationFields;
   first := CheckAllStationFields(fields);
   if first >= 0 then
      begin
      ShowStationProblem(fields, first, True);
      Result := False;
      Exit;
      end;

   // A CALLSIGN THAT DOES NOT LOOK LIKE ONE IS QUERIED, NOT REFUSED (NY4I: "if
   // it looks wrong ask the user to confirm... but accept it if they confirm").
   //
   // Refusing outright would be worse than useless.  IsAGoodCall is a syntax
   // heuristic and real operators hold calls it will not love -- special event
   // calls, unusual prefixes, /MM.  A settings screen that will not accept the
   // operator's own callsign is a bug however good the checker is.  So the
   // check exists to catch a TYPO, and confirming means it is taken as typed.
   //
   // IsAGoodCall, NOT LooksLikeACallSign.  They answer different questions.
   // LooksLikeACallSign asks "is this token in a RECEIVED EXCHANGE probably a
   // call", so it deliberately tolerates partials -- and it reads the global
   // `contest` for a PCC special case.  IsAGoodCall asks "is this a
   // well-formed callsign", which is what a settings field is asking, and it is
   // already extracted into uCallSignRoutines and already unit-tested.
   //
   // Blank is NOT queried: IsAGoodCall('') is False, so checking it would
   // nag every time the operator cleared the field.
   callText := Trim(edtMyCall.Text);
   if (callText <> '') and (not IsAGoodCall(callText)) then
      begin
      if MessageDlg(Format('"%s" does not look like a regular callsign.' + sLineBreak +
                           sLineBreak + 'Use it anyway?', [callText]),
                    TMsgDlgType.mtWarning,
                    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
         begin
         // Nothing saved, so the operator comes back to a panel still showing
         // what they typed and can correct it.
         Result := False;
         Exit;
         end;
      end;

   // WRITTEN THROUGH CheckCommand, NOT INTO A JSON SECTION, and that is a
   // decision rather than an omission.  Three things depend on the row still
   // being applied by CFGCA:
   //
   //   1. EVERY 'MY' ROW IS crNetwork:1 -- it is pushed to the other stations
   //      in a multi-op network when it changes, and uNet.pas:318 applies an
   //      INBOUND change by calling CheckCommand.  csJSON makes CheckCommand
   //      inert, so a change made at another position would be accepted,
   //      written to the ini, and never reach the program.
   //      (STALE since CFGCA went: of these rows only MY CONTINENT is in
   //      uCFG.SHARED_WITH_PEERS, and it is sent at SaveStore -- issue 315.)
   //   2. MY CALL, MY CONTINENT, MY COUNTRY and MY ZONE carry crA hooks
   //      (F_MY_CALL, F_MY_CONTINENT, F_MY_COUNTRY, F_MY_ZONE) which derive
   //      dependent state.  A value copied past them leaves that state stale.
   //   3. CheckCommand is where the crMin/crMax bounds live.
   //
   // So Station keeps the ini as its transport for now.  The rows move to
   // csOwned -- hidden from Ctrl-J so there is ONE editor -- but stay applied.
   // Moving them to JSON needs the multi-op receive path to have somewhere else
   // to land, which is its own piece of work.
   (* EVERY STATION VALUE AS IT WAS, READ BEFORE ANY WRITE (issue 300; every
     value since schema 9 phase 2): once the station's value is written, a
     contest with no value of its own already resolves to it.
     contestSentBefore is the license year the contest SENDS (64 for a stated
     1964), the text the export uses. *)
   before := TStationFactsBefore.Create(Settings);
   if FExchangeWatch = nil then
      begin
      FExchangeWatch := TOpenLogExchangeWatch.Create;
      end;
   try
      contestSentBefore := SessionZoneTextSent(ContestIdentity(Contest));

      shownChanged := [];
      for f in fields do
         begin
         (* A BOX SHOWING THE CONTEST'S VALUE (TStationFactsShown): left as
           loaded it writes nothing -- writing would copy the contest's value
           into the station's default; changed, it writes the default and is
           asked about below even if the default did not move. *)
         if (FStationShown <> nil) and
            Settings.StationFactOfCommand(f.Command, fact) then
            begin
            if not FStationShown.WritesStation(fact, StationFieldText(f)) then
               begin
               Continue;
               end;
            if FStationShown.ShowsContest(fact) then
               begin
               Include(shownChanged, fact);
               end;
            end;
         if not ApplyIfChanged(f.Command, StationFieldSaveText(f)) then
            begin
            bad := bad + ' ' + f.Command + ' = "' + StationFieldText(f) + '"';
            Result := False;
            end;
         end;

      if cbxMyContinent.ItemIndex >= 0 then
         begin
         if not ApplyIfChanged('MY CONTINENT',
                               cbxMyContinent.Items[cbxMyContinent.ItemIndex]) then
            begin
            bad := bad + ' MY CONTINENT';
            Result := False;
            end;
         end;

      (* THE QUESTION, ONLY FOR THE VALUES THAT REALLY CHANGED AND THAT THE
        OPEN CONTEST USES (uStationFactChange.StationFactsToAsk) -- asked
        after the write, so a refused value asks nothing and leaves the
        contest exactly as it was. ONE question for all of them. A changed
        statement is written into the log now, not at the next clean close
        (Q61). *)
      asked := StationFactsToAskOnPage(before, Settings, ContestIdentity(Contest),
                                       shownChanged);
      if asked <> [] then
         begin
         scope := AskScopeFor(asked, before, ContestIdentity(Contest).DisplayName,
                              contestSentBefore);
         for fact := Low(TStationFact) to High(TStationFact) do
            begin
            if (fact in asked) and
               ApplyStationFactScope(Settings, fact, scope, before.Resolved(fact)) then
               begin
               LogStoreRecordContestStatement(StationFactCommand(fact));
               end;
            end;

         (* THEN THE CORRECTION, after "Also this contest" only: the
           contest's logged QSOs keep what each sent (log schemas 8 and 9)
           unless the operator says the old value was a mistake. Default
           No. *)
         if scope = sfsAlsoContest then
            begin
            OfferStationCorrections(asked, before, contestSentBefore);
            end;
         end;

      (* WHAT IS NOW IN FORCE, in the boxes: the contest's value where it
        states one -- after "Station default only" that is the contest's own
        again, which the question said it would be. *)
      ShowStationValuesInForce;
   finally
      before.Free;
   end;

   if not Result then
      begin
      // REPORTED, not swallowed.  A refused value means the operator's typing
      // did not take, and the only thing worse than a rejection is a silent
      // one -- they would close Preferences believing the station was set.
      (* ON THE LINE UNDER THE FIELDS, like every other Station refusal (NY4I,
        2026-11-16: no dialog). The format check above refuses first, so this
        is only what the settings model refuses beyond it. *)
      lblStationProblem.Caption := LclText(string(TC_THESEENTRIESWEREACCEPTEDBEENSAVED) + bad);
      end;
end;

procedure TPrefsForm.LoadTCIPanel;
begin
   chkTCIServer.Checked  := FStore.TCIServerEnabled;
   chkTCIBindAll.Checked := FStore.TCIBindAll;

   // A BLANK PORT MEANS "the default", which is what 0 means in the store.
   // Showing 0 would invite the operator to think the server listens on port
   // zero; the greyed prompt shows the number that will actually be used
   // without pretending it has been chosen.  Same idiom as the CI-V address
   // and auto-info hints in the radio editor.
   if FStore.TCIPort > 0 then
      begin
      edtTCIPort.Text := IntToStr(FStore.TCIPort);
      end
   else
      begin
      edtTCIPort.Text := '';
      end;
   edtTCIPort.TextHint := IntToStr(TCI_SERVER_DEFAULT_PORT);

   edtTCIMaxTx.Text := IntToStr(FStore.TCIMaxTxSeconds);
end;

procedure TPrefsForm.SaveTCIPanel;
var
   n: integer;
   txt: string;
begin
   FStore.TCIServerEnabled := chkTCIServer.Checked;
   FStore.TCIBindAll       := chkTCIBindAll.Checked;

   // Blank -> 0 -> "the server's default".  A value that is not a usable port
   // is REFUSED and the previous one kept, rather than being coerced to 0:
   // coercion would silently move the operator's server to a different port
   // and they would find out when a client failed to connect.
   txt := Trim(edtTCIPort.Text);
   if txt = '' then
      begin
      FStore.TCIPort := 0;
      end
   else if TryStrToInt(txt, n) and (n > 0) and (n <= 65535) then
      begin
      FStore.TCIPort := n;
      end
   else
      begin
      logger.Warn('[Preferences] "%s" is not a port number 1..65535 -- keeping %d',
                  [txt, FStore.TCIPort]);
      end;

   // 0 is legal here and means NO LIMIT, so it is not refused -- unlike the
   // port, where 0 means something else entirely.
   txt := Trim(edtTCIMaxTx.Text);
   if TryStrToInt(txt, n) and (n >= 0) and (n <= 3600) then
      begin
      FStore.TCIMaxTxSeconds := n;
      end
   else
      begin
      logger.Warn('[Preferences] "%s" is not 0..3600 seconds -- keeping %d',
                  [txt, FStore.TCIMaxTxSeconds]);
      end;
end;

procedure TPrefsForm.LoadLoggingPanel;
var
   level: string;
   idx: integer;
begin
   (* THE LEVEL LIST COMES FROM THE SETTING, NOT FROM THE DESIGNER.

     A populated combo BAKES ITSELF INTO THE FORM RESOURCE (learned building
     the radio editor), so designer-entered items would be a second copy of
     the level vocabulary -- one that keeps working while it drifts.

     IT ASKS THE SETTING NOW rather than walking the array, because the array
     moved to uSettingsModel with its type and is registered against the
     property. Same list, one owner: add a level to tLogLevels and its
     spelling and it appears here. *)
   cbxLogLevel.Items.BeginUpdate;
   try
      cbxLogLevel.Clear;
      for level in Settings.AllowedValuesForCommand('DEBUG LOG LEVEL') do
         begin
         cbxLogLevel.Items.Add(level);
         end;
   finally
      cbxLogLevel.Items.EndUpdate;
   end;

   (* THE LEVEL IN FORCE. The store holds a level only when an operator chose
     one; otherwise the settings object's value is the answer -- which is also
     what the store's level, when there is one, was applied into at startup. *)
   level := Trim(FStore.LogLevelName);
   if level = '' then
      begin
      Settings.TryGetByCommand('DEBUG LOG LEVEL', level);
      end;
   idx := cbxLogLevel.Items.IndexOf(UpperCase(level));
   if idx < 0 then
      begin
      // An unreadable level in the file selects nothing rather than silently
      // showing NONE, which the operator would then save and thereby turn
      // logging off without ever choosing to.
      logger.Warn('[Preferences] log level "%s" is not one this build knows',
                  [level]);
      end;
   cbxLogLevel.ItemIndex := idx;

   chkTelnetDebug.Checked     := FStore.TelnetDebug;
   chkHamLibDebug.Checked     := FStore.HamLibDebug;
   chkHamLibTrace.Checked     := FStore.HamLibTrace;
   chkHamLibAsyncOnly.Checked := FStore.HamLibAsyncOnly;

   // TCI's debug flag is SHOWN here and OWNED by the tci section -- this panel
   // is a view of it, not a second home for it.
   chkTCIDebug.Checked := FStore.TCIDebug;

   // ASK THE APPENDER, do not recompute the path.  It is a MainUnit global
   // created with 'tr4w.log' relative to the program directory; deriving it
   // again here would be a second answer to one question, and the two would
   // disagree the day the appender moves.
   if Assigned(appender) then
      begin
      lblLogFilePath.Caption := ExpandFileName(appender.FileName);
      end
   else
      begin
      lblLogFilePath.Caption := '';
      end;
end;

procedure TPrefsForm.SaveLoggingPanel;
var
   chosen: string;
   inForce: string;
begin
   (* AN OPINION IS RECORDED ONLY WHEN THE OPERATOR EXPRESSES ONE. This runs
     whatever was edited, so writing the combo into the store unconditionally
     would turn "no opinion" into an explicit level the first time anything else
     was edited -- pinning today's default in the file for good. Once the store
     holds a level it follows the combo. *)
   if cbxLogLevel.ItemIndex >= 0 then
      begin
      chosen := cbxLogLevel.Items[cbxLogLevel.ItemIndex];
      inForce := '';
      Settings.TryGetByCommand('DEBUG LOG LEVEL', inForce);
      if (Trim(FStore.LogLevelName) <> '') or
         (not UnicodeSameText(chosen, inForce)) then
         begin
         FStore.LogLevelName := chosen;
         end;
      end;

   FStore.TelnetDebug     := chkTelnetDebug.Checked;
   FStore.HamLibDebug     := chkHamLibDebug.Checked;
   FStore.HamLibTrace     := chkHamLibTrace.Checked;
   FStore.HamLibAsyncOnly := chkHamLibAsyncOnly.Checked;
   FStore.TCIDebug        := chkTCIDebug.Checked;
   (* The running program takes them at Save: ApplyEditedPages, and SaveStore for
     the TCI trace. *)
end;

procedure TPrefsForm.cbxLogLevelChange(Sender: TObject);
begin
   // AN EMPTY HANDLER IS NOT THE SAME AS NO HANDLER, and that is the whole bug.
   //
   // This was empty, on the reasoning that nothing should be applied until Save.
   // That reasoning is right -- DiscardChanges really does reload from disk, so
   // applying here would survive a Cancel that promised to discard it.  But
   // HookDirtyMarker attaches MarkDirty only to a control with NO handler
   // assigned, so merely EXISTING stopped this combo from marking the form
   // dirty: Apply stayed greyed, the close prompt never appeared, and choosing
   // a log level and shutting the window lost it in silence.
   //
   // Mark, do not apply.  That keeps the Cancel contract and lets Apply, OK and
   // the close prompt do what they are for.
   Dirty := True;
end;

procedure TPrefsForm.btnOpenLogFileClick(Sender: TObject);
var
   fileName: string;
begin
   if not Assigned(appender) then
      begin
      ShowMessage(TC_LOGGINGRUNNINGSOTHERENOFILEOPEN);
      Exit;
      end;

   fileName := ExpandFileName(appender.FileName);
   if not FileTextExists(fileName) then
      begin
      ShowMessage(Format(TC_THERENOLOGFILEYETS, [fileName]));
      Exit;
      end;

   // OpenDocument, so the operator's own choice of text editor opens it --
   // the LCL's own launcher, which is ShellExecute here and xdg-open or `open`
   // elsewhere.  Nothing is written and the file stays open in the appender --
   // which is why there is no "Clear log file" button beside this one: the
   // rolling appender holds the handle, and truncating underneath it is not
   // something to do casually from a settings screen.
   LCLIntf.OpenDocument(fileName);
end;

procedure TPrefsForm.cbxRadio1Change(Sender: TObject);
begin
   SlotRadioChanged(cbxRadio1, cbxRadio2, cbxCW1);
end;

procedure TPrefsForm.cbxRadio2Change(Sender: TObject);
begin
   SlotRadioChanged(cbxRadio2, cbxRadio1, cbxCW2);
end;

// A slot's RADIO changed, so that slot's CW-output list is stale: "CW by CAT"
// and "Radio keyer port" are offered only when THAT radio provides them.
// Capturing the field alone left the list built for the previously displayed
// radio, so choosing a K4 in a profile whose slot had been empty offered no
// CW-by-CAT at all -- it looked as though the option belonged to some other
// profile (NY4I, 2026-08-08).
//
// WHICH SLOT IS A PARAMETER, not something to work out from Sender.  This used
// to be one handler on both combos that opened with `if Sender = cbxRadio2`,
// and that comparison is uncheckable: TObject against TObject compiles whatever
// is passed, so a third combo wired to it would silently take the slot-1 branch
// (NY4I 2026-08-08).  The two callers above already know which slot they are.
//
// Only the changed slot is rebuilt: refilling both would reset the other
// slot's selection to whatever its stored value is, discarding an edit the
// operator had just made and not yet saved.
procedure TPrefsForm.SlotRadioChanged(const aThisCombo, aOtherCombo, aThisCWCombo: TSearchBox);
var
   prof: TStationProfile;
   thisCombo, otherCombo: TSearchBox;
   chosen, taken, previous: string;
begin
   thisCombo  := aThisCombo;
   otherCombo := aOtherCombo;

   if Loading then
      begin
      CaptureProfileFields;
      Exit;
      end;

   // ENFORCED HERE, not by the greying below.  FMX greys a disabled list item
   // but still SELECTS it: TComboListBox.MouseUp resolves the click through
   // ItemByPoint, which tests only Visible, and then assigns ItemIndex
   // unconditionally (FMX.ListBox.pas).  So Enabled := False on a combo item is
   // presentation only -- it was shipped as if it were a constraint and NY4I
   // could still pick the same radio twice (2026-08-08).  The greying stays as
   // the AFFORDANCE; this is the rule.
   //
   // Read BEFORE CaptureProfileFields, because that is what overwrites the
   // profile with the new selection -- the old value is the only thing that can
   // be reverted to.
   prof   := CurrentProfile;
   chosen := SelectedTag(thisCombo);
   taken  := SelectedTag(otherCombo);

   if (prof <> nil) and (Trim(chosen) <> '') and SameText(chosen, taken) then
      begin
      { AN ID, because that is what the combo's tag now is and what
        SelectByTag below will look for. Reverting to a NAME would match no
        item and silently clear the slot. }
      if thisCombo = cbxRadio2 then
         begin
         previous := prof.Radio2Id;
         end
      else
         begin
         previous := prof.Radio1Id;
         end;

      // REVERTED SILENTLY.  The row the operator clicked says "(in use as
      // Radio 1)" in as many words, so the reason was on screen before the
      // click -- a modal afterwards only repeats it, later and more loudly.
      //
      // It also removes a real defect rather than papering over it: showing a
      // message box from inside a combo's OnChange put the dialog up TWICE
      // (NY4I 2026-08-08).  Reverting is a control assignment, which the
      // Loading guard already covers; a modal is re-entrant in a way no guard
      // here was going to make reliable.
      BeginLoading;
      try
         SelectByTag(thisCombo, previous);
      finally
         EndLoading;
      end;
      Exit;
      end;

   CaptureProfileFields;

   // Refilling fires the combo's own OnChange; the guard stops that from
   // writing a half-built list back into the profile.
   BeginLoading;
   try
      FillCWOutputCombo(aThisCWCombo, SelectedTag(aThisCWCombo), SelectedTag(thisCombo));

      // The OTHER slot's list is now stale: whatever this slot just took must
      // become unavailable over there, and whatever it released must come back.
      // Rebuilt preserving that slot's own selection, so refreshing the greying
      // never changes a choice the operator made.
      FillRadioNameCombo(cbxRadio1, SelectedTag(cbxRadio1), SelectedTag(cbxRadio2), TC_PREFS_RADIO2);
      FillRadioNameCombo(cbxRadio2, SelectedTag(cbxRadio2), SelectedTag(cbxRadio1), TC_PREFS_RADIO1);
   finally
      EndLoading;
   end;

   // The refill may have dropped a choice the new radio cannot provide, so the
   // profile must be re-read from the controls rather than left at the value
   // captured above.
   CaptureProfileFields;
end;

{ ------------------------------------------------- UDP broadcast section --- }

// The stream's name for the OPERATOR.  Deliberately not UDPStreamName, which is
// the storage spelling ('appInfo') and must stay stable in the file whatever
// the UI calls it.
function UDPStreamCaption(const aStream: TUDPStream): string;
begin
   case aStream of
      usContact: Result := TC_PREFS_UDPSTREAM_CONTACT;
      usRadio:   Result := TC_PREFS_UDPSTREAM_RADIO;
      usScore:   Result := TC_PREFS_UDPSTREAM_SCORE;
      usRotor:   Result := TC_PREFS_UDPSTREAM_ROTOR;
      usLookup:  Result := TC_PREFS_UDPSTREAM_LOOKUP;
      usAppInfo: Result := TC_PREFS_UDPSTREAM_APPINFO;
   else
      // A stream added to the enum with no caption here: show the storage name
      // rather than an empty column, so it is visibly unfinished instead of
      // invisibly missing.
      Result := UDPStreamName(aStream);
   end;
end;

function TPrefsForm.UDPRowText(const aDestination: TUDPDestination): string;
var
   st: TUDPStream;
   streams: string;
begin
   streams := '';
   for st := Low(TUDPStream) to High(TUDPStream) do
      begin
      if aDestination.Carries(st) then
         begin
         if streams <> '' then
            begin
            streams := streams + ', ';
            end;
         streams := streams + UDPStreamCaption(st);
         end;
      end;

   // The editor refuses to save a destination carrying nothing, so this is only
   // reachable through a hand-edited file -- and it must READ as wrong rather
   // than as a row with an empty column.
   if streams = '' then
      begin
      streams := TC_PREFS_UDPNOSTREAMS;
      end;

   // Address, port and streams all on the row: "which port does radio info go
   // to" is answerable without opening anything.
   Result := Format('%s:%d   %s', [aDestination.Address, aDestination.Port, streams]);
end;

procedure TPrefsForm.RefreshUDPList;
var
   keep: integer;
   i: integer;
begin
   if FUDPConfig = nil then
      begin
      Exit;
      end;

   // The two checkboxes below fire OnChange when assigned, and their handlers
   // capture and mark the panel dirty.  Without this guard, merely OPENING
   // Preferences would light up Apply.
   BeginLoading;
   try
      keep := lstUDPDestinations.ItemIndex;

      ClearListItems(lstUDPDestinations);
      for i := 0 to FUDPConfig.DestinationCount - 1 do
         begin
         lstUDPDestinations.Items.Add(UDPRowText(FUDPConfig.Destination[i]));
         end;

      // Selection restored by POSITION, which is what it means here: the list
      // is the config's own order and the operator's mental row number.
      if (keep >= 0) and (keep < lstUDPDestinations.Items.Count) then
         begin
         lstUDPDestinations.ItemIndex := keep;
         end;

      chkUDPEnabled.Checked := FUDPConfig.Enabled;
      chkUDPAllQSOs.Checked := FUDPConfig.AllQSOs;
   finally
      EndLoading;
   end;
end;

function TPrefsForm.SelectedUDPDestination: TUDPDestination;
begin
   Result := nil;
   if (FUDPConfig = nil) or (lstUDPDestinations.ItemIndex < 0) then
      begin
      Exit;
      end;
   if lstUDPDestinations.ItemIndex >= FUDPConfig.DestinationCount then
      begin
      Exit;
      end;
   Result := FUDPConfig.Destination[lstUDPDestinations.ItemIndex];
end;

procedure TPrefsForm.btnUDPAddClick(Sender: TObject);
begin
   if not ReleaseShowingEditor(FUDPEditor) then
      begin
      Exit;
      end;
   if FUDPEditor = nil then
      begin
      FUDPEditor := TfrmUDPDestinationEdit.Create(Self);
      KeepAbovePreferences(FUDPEditor);
      end;

   FUDPEditIsNew  := True;
   FUDPEditTarget := nil;
   FreeAndNil(FUDPEditClone);

   // Opens on the compiled-in defaults with contacts ticked: that is what most
   // stations are adding, and an empty dialog makes the operator supply three
   // answers to add the ordinary case.
   FUDPEditClone := TUDPDestination.Create(UDP_DEFAULT_ADDRESS, UDP_DEFAULT_PORT,
                                           [usContact]);
   FUDPEditor.EditDestination(FUDPEditClone, UDPEditorDone);
end;

procedure TPrefsForm.EditSelectedUDPDestination;
var
   target: TUDPDestination;
begin
   if not ReleaseShowingEditor(FUDPEditor) then
      begin
      Exit;
      end;
   target := SelectedUDPDestination;
   if target = nil then
      begin
      Exit;
      end;

   if FUDPEditor = nil then
      begin
      FUDPEditor := TfrmUDPDestinationEdit.Create(Self);
      KeepAbovePreferences(FUDPEditor);
      end;

   // A CLONE, so Cancel costs nothing -- the same rule the radio and keyer
   // editors follow.  The original is remembered so the accepted values can be
   // assigned back onto it, keeping the object identity the list indexes.
   FUDPEditIsNew  := False;
   FUDPEditTarget := target;
   FreeAndNil(FUDPEditClone);
   FUDPEditClone := target.Clone;
   FUDPEditor.EditDestination(FUDPEditClone, UDPEditorDone);
end;

procedure TPrefsForm.btnUDPEditClick(Sender: TObject);
begin
   EditSelectedUDPDestination;
end;

procedure TPrefsForm.lstUDPDestinationsDblClick(Sender: TObject);
begin
   EditSelectedUDPDestination;
end;

procedure TPrefsForm.UDPEditorDone(const aAccepted: boolean);
var
   clash: TUDPDestination;
begin
   if not aAccepted then
      begin
      FreeAndNil(FUDPEditClone);
      Exit;
      end;

   // REFUSED HERE, not at save time.  The same address and port twice would
   // send everything it carries twice, and Validate would then block a save the
   // operator cannot see the cause of.  Told now, while the dialog they just
   // accepted is still what they are thinking about.
   clash := FUDPConfig.FindDestination(FUDPEditClone.Address, FUDPEditClone.Port);
   if (clash <> nil) and (clash <> FUDPEditTarget) then
      begin
      ShowMessage(Format(TC_PREFS_UDPDUPLICATE,
                         [FUDPEditClone.Address, FUDPEditClone.Port]));
      FreeAndNil(FUDPEditClone);
      Exit;
      end;

   if FUDPEditIsNew then
      begin
      FUDPConfig.AddDestination(FUDPEditClone.Address, FUDPEditClone.Port,
                                FUDPEditClone.Streams);
      end
   else if FUDPEditTarget <> nil then
      begin
      // Assigned onto the existing object rather than replaced, so the list
      // position and anything holding it stay valid.
      FUDPEditTarget.Assign(FUDPEditClone);
      end;

   // The clone is ours either way: AddDestination builds its own object from
   // the values, so this is not an ownership transfer.
   FreeAndNil(FUDPEditClone);

   Dirty := True;
   RefreshUDPList;
end;

procedure TPrefsForm.btnUDPRemoveClick(Sender: TObject);
var
   target: TUDPDestination;
   index: integer;
begin
   target := SelectedUDPDestination;
   if target = nil then
      begin
      Exit;
      end;

   index := lstUDPDestinations.ItemIndex;
   if MessageDlg(Format(TC_PREFS_UDPCONFIRMREMOVE, [target.Address, target.Port]),
                 TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0) <> mrYes then
      begin
      Exit;
      end;

   FUDPConfig.RemoveDestination(index);
   Dirty := True;
   RefreshUDPList;
end;

procedure TPrefsForm.btnUDPTestClick(Sender: TObject);
var
   target: TUDPDestination;
   err: string;
begin
   target := SelectedUDPDestination;
   if target = nil then
      begin
      ShowMessage(TC_PREFS_UDPSELECTFIRST);
      Exit;
      end;

   // Tests the ROW, not the configuration: it works whether or not the master
   // switch is on and whether or not the panel has been saved, because "does
   // this endpoint work" is a different question from "am I broadcasting".
   if UDPBroadcaster.TestDestination(target.Address, target.Port, err) then
      begin
      // SENT, not delivered -- UDP cannot tell us the difference and neither
      // can this message.
      ShowMessage(Format(TC_PREFS_UDPTESTSENT, [target.Address, target.Port]));
      end
   else
      begin
      ShowMessage(err);
      end;
end;

procedure TPrefsForm.CaptureUDPFields;
begin
   if (FUDPConfig = nil) or Loading then
      begin
      Exit;
      end;
   FUDPConfig.Enabled := chkUDPEnabled.Checked;
   FUDPConfig.AllQSOs := chkUDPAllQSOs.Checked;
   Dirty := True;
end;

procedure TPrefsForm.chkUDPEnabledChange(Sender: TObject);
begin
   CaptureUDPFields;
end;

procedure TPrefsForm.chkUDPAllQSOsChange(Sender: TObject);
begin
   CaptureUDPFields;
end;

(* A handler of its own, so the blanket dirty hook leaves this box alone:
  hence the MarkDirty here. *)
procedure TPrefsForm.chkTwoRadioModeChange(Sender: TObject);
begin
   ShowTwoRadioEnables;
   MarkDirty(Sender);
   if not Loading then
      begin
      ShowTwoRadioModeInBothBoxes(chkTwoRadioMode.Checked);
      end;
end;

procedure TPrefsForm.ShowTwoRadioModeInBothBoxes(aOn: boolean);
var
   active: TStationProfile;
begin
   active := FStore.ActiveProfile;
   BeginLoading;
   try
      chkTwoRadioMode.Checked := aOn;
      if active <> nil then
         begin
         active.TwoRadioMode := aOn;
         if CurrentProfile = active then
            begin
            chkSO2R.Checked := aOn;
            end;
         end;
   finally
      EndLoading;
   end;
end;

procedure TPrefsForm.ReloadTwoRadioMode;
var
   i: integer;
begin
   ShowTwoRadioModeInBothBoxes(StationTwoRadioMode);
   (* And the binding, which compares an edit with what it loaded. *)
   for i := 0 to FBindings.Count - 1 do
      begin
      if FBindings.Item(i).Control = chkTwoRadioMode then
         begin
         FBindings.Item(i).Load;
         end;
      end;
end;

procedure TPrefsForm.ShowTwoRadioEnables;
var
   boxes: array[0..7] of TCheckBox;
   i: integer;
begin
   boxes[0] := chkAltDBuffer;
   boxes[1] := chkAltDCQ;
   boxes[2] := chkAlwaysBlindCQ;
   boxes[3] := chkSkipActiveBand;
   boxes[4] := chkInBandLockout;
   boxes[5] := chkQSYInactive;
   boxes[6] := chkSwapRelaySense;
   boxes[7] := chkWaitForStrength;
   for i := Low(boxes) to High(boxes) do
      begin
      boxes[i].Enabled := chkTwoRadioMode.Checked;
      end;
end;

(* The control bound to aKey, or nil when no binding names it.  Asked of the
  bindings rather than kept, because a generated row is freed and rebuilt on
  every reload. *)
function TPrefsForm.BoundControl(const aKey: string): TWinControl;
var
   i: integer;
begin
   Result := nil;
   if FBindings = nil then
      begin
      Exit;
      end;
   for i := 0 to FBindings.Count - 1 do
      begin
      if UnicodeSameText(FBindings.Item(i).Key, aKey) then
         begin
         Result := FBindings.Item(i).Control;
         Exit;
         end;
      end;
end;

procedure TPrefsForm.WireDigitalEngineRow;
var
   ctl: TWinControl;
begin
   ctl := BoundControl('digital.selectedEngine');
   if ctl is TSearchBox then
      begin
      TSearchBox(ctl).OnChange := GeneratedDigitalEngineChange;
      end;
end;

(* Replaces the MarkDirty HookDirtyMarker gave the row: hence the MarkDirty. *)
procedure TPrefsForm.GeneratedDigitalEngineChange(Sender: TObject);
begin
   ShowDigitalEngineEnables;
   MarkDirty(Sender);
end;

(* fldigi's address and port mean nothing while MMTTY sends: grey them then.
  An engine row that is not a combo (no allow-list) leaves them enabled. *)
procedure TPrefsForm.ShowDigitalEngineEnables;
var
   engine, host, port: TWinControl;
   useFldigi: boolean;
begin
   engine := BoundControl('digital.selectedEngine');
   if not (engine is TSearchBox) then
      begin
      Exit;
      end;
   useFldigi := UnicodeSameText(Trim(TSearchBox(engine).Text), DIGITAL_ENGINE_FLDIGI);
   host := BoundControl('digital.fldigiHost');
   port := BoundControl('digital.fldigiPort');
   if host <> nil then
      begin
      host.Enabled := useFldigi;
      end;
   if port <> nil then
      begin
      port.Enabled := useFldigi;
      end;
end;

function TPrefsForm.ApplyNow(const aActivate: boolean): boolean;
var
   prof, active: TStationProfile;
   err, conflicts, changed, notice: string;
begin
   Result := False;

   (* A STATION FIELD STILL WRONG REFUSES THE SAVE before anything is
     captured: the page is shown, focus goes to the field and the line under
     the fields says why. False keeps the dialog open for OK and for the X's
     "save" answer. *)
   if not StationPageReadyToSave then
      begin
      Exit;
      end;

   (* A SPECIAL CALL TYPED AND NOT ADDED YET IS ADDED. One that is refused keeps
     the dialog open, on that field, with the reason under it. *)
   if not SpecialCallTypedIsStored then
      begin
      if not KeepTypedSpecialCall then
         begin
         FocusControlOnItsSection(FSpecialCallBox);
         Exit;
         end;
      end;

   (* A CLUSTER NAME STILL REFUSED: saving would keep the old name and drop what
     was typed. The reason is beside the box. *)
   if ClusterNameIsTaken then
      begin
      FocusControlOnItsSection(edtClusterName);
      Exit;
      end;

   CaptureProfileFields;

   if not StoreReadyToSave(err) then
      begin
      if err <> '' then
         begin
         ShowMessage(err);
         end;
      Exit;
      end;

   (* FROM HERE THE RUNNING PROGRAM IS WRITTEN. A Station page that was not
     accepted keeps the window open, with the reason on it. *)
   if not ApplyEditedPages then
      begin
      Exit;
      end;

   if not SaveStore(err) then
      begin
      if err <> '' then
         begin
         ShowMessage(err);
         end;
      Exit;
      end;

   Dirty := False;

   (* SAID IN A BOX (issue 393): the status line alone is on one page, and OK
     closes the window over it.  Here, so it is said once per Save however the
     rest of this goes -- Activate saves a second time below. ONE BOX for all
     that was saved and is not in use yet: the exchange of the open log (issue
     535) is said in it too. *)
   notice := '';
   if FExchangeWatch <> nil then
      begin
      notice := FExchangeWatch.Notice;
      FreeAndNil(FExchangeWatch);
      end;
   if FLoggersNotApplied > 0 then
      begin
      if notice <> '' then
         begin
         notice := notice + sLineBreak + sLineBreak;
         end;
      notice := notice + UnicodeFormat(SLoggerGridSavedNotApplied, [FLoggersNotApplied]);
      end;
   if notice <> '' then
      begin
      ShowMessage(notice);
      end;

   if not aActivate then
      begin
      Result := True;

      (* SAVING AN EDIT TO A RADIO THAT IS ON THE AIR MUST REACH THAT RADIO.

        It did not, and that is the whole of NY4I's IC-9700 episode
        (2026-09-24, and he had met it before without pinning it down): a
        radio's settings reach the running program ONLY through
        ApplyRadioToSlot, which runs at startup and from ApplyProfile.  Save
        called neither, so the corrected LAN password went into the library
        while the live radio kept offering the blank one it was handed at
        startup -- for the rest of the session, through every reconnection and
        through Reset Radio Ports, each of which faithfully logged
        'network credentials set' with the stale value.  Restarting TR4W fixed
        it, which is what made it look intermittent.

        STILL NOT A BLANKET RE-APPLY.  The comment on the Apply button is
        right: editing a radio you are not using must not restart the ones you
        are.  So this asks the narrower question -- has a radio the ACTIVE
        profile actually has in a slot changed since it was applied -- and does
        nothing at all otherwise. *)
      if ActiveRadioSettingsChanged(FStore, changed, FKeyerStore) then
         begin
         active := FStore.ActiveProfile;
         if active <> nil then
            begin
            logger.Info('[Prefs] "%s" is in the active profile and its settings ' +
                        'changed -- re-applying profile "%s" so the running radio ' +
                        'gets them',
                        [changed, active.Name]);
            if not ApplyProfile(FStore, active, err, FKeyerStore) then
               begin
               (* Reported, never silent: the operator has just saved a change
                 that is now in the library and NOT in force, which is exactly
                 the divergence this whole path exists to end. *)
               logger.Error('[Prefs] re-apply after save failed: %s', [err]);
               ShowMessage(err);
               end;
            end;
         end
      else
         begin
         (* CW SPEED SYNC IS ONE FLAG ON THE LIVE RADIO, not a reason to
           restart it.  It reached the radio only through Activate Profile,
           so a ticked box looked saved and did nothing until then (RTC,
           2026-11-01). *)
         ApplyActiveSpeedSync(FStore);
         end;

      Exit;
      end;

   prof := CurrentProfile;
   if prof = nil then
      begin
      (* NOT A DEAD END (issue 440): the message says what a profile is and
        where it is chosen, and offers to create one -- the New... button's
        own routine, so there is one way a profile is made.  The new profile
        is selected and its Radio 1 box is empty; Activate is pressed again
        once a radio is chosen there.  Escape and Cancel do nothing. *)
      logger.Info('[Prefs] Activate with no station profile selected');
      if QuestionDlg(TC_PREFS_PROFILES, SPrefsNoProfileHow, mtInformation,
                     [mrYes, SPrefsNoProfileCreate, 'IsDefault',
                      mrCancel, 'IsCancel'], 0) = mrYes then
         begin
         btnNewProfileClick(btnNewProfile);
         end;
      Exit;
      end;

   // Advisory, not fatal: some collisions are legitimate on a shared cable, so
   // the operator decides.  Validate has already refused the ones that cannot
   // work at all.
   conflicts := DescribePortConflicts(FStore, prof, FKeyerStore);
   if (conflicts <> '') and (not ConfirmPortConflicts(conflicts)) then
      begin
      Exit;
      end;

   if not ApplyProfile(FStore, prof, err, FKeyerStore) then
      begin
      ShowMessage(err);
      Exit;
      end;

   // ApplyProfile sets the active name; persist that too, or a restart would
   // come up on the previously active profile.
   if not SaveStore(err) then
      begin
      if err <> '' then
         begin
         ShowMessage(err);
         end;
      Exit;
      end;

   RefreshProfileFields;
   RefreshSettingPages;
   ShowMessage(Format(TC_PREFS_APPLIED, [prof.Name]));
   Result := True;
end;

procedure TPrefsForm.btnActivateClick(Sender: TObject);
var
   oldCaption: string;
begin
   // ACTIVATING TAKES SECONDS AND LOOKS LIKE NOTHING (NY4I).  Both radios are
   // closed and reopened, and closing waits on the OS and on a polling thread
   // noticing -- so the window sits there with no cursor change and no message,
   // which reads as a hang.  An operator who clicks again during it starts a
   // SECOND teardown on top of the first.
   //
   // The button says what is happening and is disabled while it happens, which
   // costs nothing and removes the double-click.  Whether the wait itself can
   // be shortened is a separate question, and the per-phase timings now in the
   // log are what will answer it.
   oldCaption := btnActivate.Caption;
   btnActivate.Caption    := 'Activating...';
   btnActivate.Enabled := False;
   try
      // Repainted before the work starts, or the new caption never appears --
      // the whole apply runs without returning to the message loop.
      Application.ProcessMessages;

      // AFTER ProcessMessages, deliberately.  The FMX Cursor property was set
      // here originally and showed nothing: FMX applies a cursor on the next
      // WM_SETCURSOR, and Windows only sends one when the pointer MOVES -- which
      // it does not, because it is resting on the button that was just clicked.
      // Pumping the queue therefore repaints the caption and still leaves the
      // cursor alone.
      //
      // Win32 SetCursor changes it now, and it survives the whole apply because
      // nothing after this point pumps the message that would reset it.  It goes
      // after ProcessMessages so that the pump cannot undo it.  Same reasoning
      // as LoadClusterServerList; see the longer note there.
      ShowBusyCursor;
      ApplyNow(True);
   finally
      RestoreCursor;
      btnActivate.Caption    := oldCaption;
      btnActivate.Enabled := True;
   end;
end;

procedure TPrefsForm.btnApplyClick(Sender: TObject);
begin
   // Apply saves but does NOT activate: an operator adjusting a radio they are
   // not currently using should not have their live radios restarted.
   ApplyNow(False);
end;

procedure TPrefsForm.btnOKClick(Sender: TObject);
var
   sw: TStopwatch;
begin
   sw := TStopwatch.StartNew;
   if ApplyNow(False) then
      begin
      LogPhase(sw, 'OK: ApplyNow', True);
      Hide;
      LogPhase(sw, 'OK: Hide');
      end;
end;

procedure TPrefsForm.DiscardChanges;
var
   sw: TStopwatch;
begin
   // Throw the working copy away and reload from disk, so that reopening shows
   // what is actually stored rather than the edits just abandoned.
   //
   // NOTE THE COST: this repeats the whole of RefreshAll, which is the same work
   // construction does -- including the COM enumeration and the cluster file.
   // That is why the CLOSE is timed too; NY4I reported a delay on the way out as
   // well as on the way in, and this is the only path that could explain it.
   // ITS OWN WATCH, not FTiming.  The nested phase logging restarts FTiming, so
   // a total read from it afterwards reports only the last phase -- which is
   // exactly what it did on the first run here: 2 ms against a 3.6 s reality.
   sw := TStopwatch.StartNew;
   FStore.Clear;
   LoadStore;
   FSavedRotatorEndpoint := LiveRotatorEndpointKey(FStore);
   RefreshAll;
   // CLEARED AFTER THE REFRESH, not before.  Repopulating the controls fires
   // their change events, and while Loading suppresses the marker, clearing the
   // flag first would leave the form dirty the moment anything slipped past that
   // guard -- discarding changes and being told there are unsaved changes.
   Dirty := False;
   LogPhase(sw, 'CANCEL: reload', True);
end;

(* CANCEL, AND SO ESC, CLOSE THE WAY THE X DOES: FormClose asks when there
  are unsaved changes.  Discarding here without a question lost a radio just
  added (NY4I, 2026-12-04). *)
procedure TPrefsForm.btnCancelClick(Sender: TObject);
begin
   Close;
end;

procedure TPrefsForm.FormShow(Sender: TObject);
begin
   // A FRESH SEARCH BOX ON EVERY OPENING.  This form is a cached singleton
   // shown modeless (ShowPreferences reuses gPrefsForm), so everything about it
   // survives a close -- including the search text.  Reopening Preferences
   // showed the PREVIOUS search still sitting in the box while the results list
   // it belonged to was long hidden, which is text describing nothing on
   // screen.  NY4I, 2026-08-18.
   //
   // Assigning Text fires edtSearchChange -> RunSearch(''), which takes the
   // empty-needle path and hides the results, so this needs no second call and
   // cannot leave a stale hit list behind.
   //
   // NOT cleared when a hit is CHOSEN, which is the other half of what NY4I
   // raised. ActivateSearchHit already hides the list; keeping the text is what
   // lets a search with several matches be revisited -- type one character and
   // the list is back -- and the box AutoSelects on focus, so replacing the
   // query is still a single action. Clearing there would mean retyping the
   // whole query to check the second match, which is the common case.
   edtSearch.Text := '';

   (* THE SPECIAL CALLS LIST IS SETTINGS' ALONE, NOT A STORE ROW: a right-click
     on a spot changes it while this form is closed, so it is read again on
     every opening, with empty boxes: what they held is from last time. *)
   FillSpecialCallBoxes('', '');
   if FSpecialMessage <> nil then
      begin
      FSpecialMessage.Caption := '';
      end;
   LoadSpecialCallRows;

   (* THE STATION PAGE SHOWS WHAT THE CONTEST USES NOW (NY4I, 2026-11-17).
     This form is a cached singleton, loaded once at construction and again
     after each Apply; a contest's own values can change while it is closed,
     so an untouched page is reloaded on every opening. A page with unsaved
     edits is left as the operator left it. *)
   if not FDirty then
      begin
      BeginLoading;
      try
         LoadStationPanel;
         ReloadTwoRadioMode;
      finally
         EndLoading;
      end;
      ShowUnsavedWork;
      end;

   (* EVERY STATION FIELD JUDGED ON EACH OPENING, so a bad stored value is
     marked whichever way the page was reached. No focus is moved. *)
   ShowStationProblem(StationFields, CheckAllStationFields(StationFields), False);
end;

function TPrefsForm.SaveBeforeClosing: boolean;
begin
   Result := ApplyNow(False);
end;

(* AN EDITOR IS OWNED BY PREFERENCES, so the window system keeps it above:
  raising Preferences hid it, and coming back from another program raises
  Preferences last (uMainForm.TActivationRaiser; NY4I, 2026-12-28). *)
procedure TPrefsForm.KeepAbovePreferences(const aEditor: TCustomForm);
begin
   aEditor.PopupParent := Self;
   aEditor.PopupMode   := Forms.pmExplicit;
end;

procedure TPrefsForm.BringToFrontWithEditors;
var
   group: array of TCustomForm;
   f: TCustomForm;
   i: integer;
begin
   (* IN THE ORDER THEY WERE, the front one last, so the window the operator was
     in is the active one again. Listed first: raising reorders the list. *)
   group := nil;
   for i := Screen.CustomFormCount - 1 downto 0 do
      begin
      f := Screen.CustomFormsZOrdered[i];
      if f.Visible and
         ((f = Self) or (f = FEditor) or (f = FKeyerEditor) or (f = FUDPEditor)) then
         begin
         SetLength(group, Length(group) + 1);
         group[High(group)] := f;
         end;
      end;

   for i := 0 to High(group) do
      begin
      group[i].BringToFront;
      end;
end;

function TPrefsForm.ReleaseShowingEditor(const aEditor: TCustomForm): boolean;
begin
   Result := True;
   if (aEditor = nil) or (not aEditor.Visible) then
      begin
      Exit;
      end;
   (* Close, not Hide: the editor's own close asks about changes, saves or
     discards, and reports to its Done handler -- all before the caller
     touches the edit target the handler reads. *)
   aEditor.Close;
   Result := not aEditor.Visible;
   if not Result then
      begin
      aEditor.BringToFront;
      end;
end;

procedure TPrefsForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
   CancelRotatorFind;
   (* The X is easy to hit by accident, so unsaved work gets a question rather
     than being silently kept OR silently thrown away -- the one question
     every editing dialog asks (uLCLFormHelpers.MayCloseWithChanges). Cancel
     in it, or a save that fails, keeps the window open. A special call typed
     and not added yet is unsaved work too, and so is a park. *)
   if not MayCloseWithChanges(HasUnsavedWork, LclText(TC_PREFS_UNSAVEDTITLE),
                              SaveBeforeClosing, DiscardChanges) then
      begin
      Action := caNone;
      Exit;
      end;

   (* Any grid column dragged on these pages -- the external loggers, the
     colours (issue 234). A width is a view preference, not a setting, so it
     is kept whether the edits were saved or discarded. *)
   FlushColumnWidths;

   // Hide, never free: freeing a form from inside its own event handler is the
   // classic way to crash on the way out, and reopening should be instant.
   Action := caHide;
end;

initialization

finalization
   FreeAndNil(gPrefsForm);
   FreeAndNil(gPlacements);

end.
