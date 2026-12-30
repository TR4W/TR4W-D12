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
unit uKeyerEditForm;
{$I ..\..\tr4w.inc}

{
  The keyer editor: one CW keying DEVICE, edited in isolation.

  Built as a designed form from the start -- the layout is in uKeyerEditForm.fmx
  and edited in the IDE.  Everything about the shape of this unit follows
  uRadioEditForm, which is the worked example: published control fields whose
  names match the .fmx exactly, published event handlers (TWriter stores an
  event as the NAME of a published method, so a private one is silently not
  written to the resource), captions from the designer, and population in code.

  MODELESS, like the radio editor, and for the same reason: ShowModal runs FMX's
  own message loop, which would stop TR4W's -- and therefore its key handling,
  CW timing and radio servicing -- for as long as the dialog is up.  The result
  comes back through a callback.

  ONLY DEVICES WITH THEIR OWN SETTINGS ARE EDITED HERE -- a WinKeyer or a YCCC
  SO2R+ box.  Keying on a radio's own port, or by CAT, is part of that RADIO's
  setup, and which method a slot uses is the PROFILE's choice.  See
  uKeyerConfigStore's header for where that line falls and why.
}

interface

uses
   SysUtils,
   Classes,
   System.UITypes,
   Controls,
   Forms,
   StdCtrls,
   uSearchBox,
   ExtCtrls,
   uKeyerConfigStore,
   uWinKey,             // TwkTiming
   uWinKeyerCheck,
   uLCLFormHelpers,     // TPortNote
  uTR4WStrings;

type
   TKeyerEditDone = procedure(const aAccepted: boolean) of object;

   TfrmKeyerEdit = class(TForm)
      (* EVERYTHING BUT THE FOOTER BUTTONS, in one panel another window can
        take whole -- see EditKeyerIn.  The controls are still this form's
        components, named as before. *)
      pnlContent: TPanel;
      lblName: TLabel;
      edtName: TEdit;
      lblPort: TLabel;
      cbxPort: TSearchBox;
      btnTestPort: TButton;

      grpWinKeyer: TGroupBox;
      lblWKKeyerMode: TLabel;
      cbxWKKeyerMode: TSearchBox;
      lblWKSidetone: TLabel;
      cbxWKSidetone: TSearchBox;
      lblWKWeight: TLabel;
      edtWKWeight: TEdit;
      lblWKLeadIn: TLabel;
      edtWKLeadIn: TEdit;
      lblWKTail: TLabel;
      edtWKTail: TEdit;
      lblWKRatio: TLabel;
      edtWKRatio: TEdit;
      lblWKFirstExt: TLabel;
      edtWKFirstExt: TEdit;
      lblWKComp: TLabel;
      edtWKComp: TEdit;
      lblWKSwitchpoint: TLabel;
      edtWKSwitchpoint: TEdit;
      lblWKRadio1KeyPort: TLabel;
      cbxWKRadio1KeyPort: TSearchBox;
      lblWKRadio2KeyPort: TLabel;
      cbxWKRadio2KeyPort: TSearchBox;
      chkWKAutospace: TCheckBox;
      chkWKCTSpacing: TCheckBox;
      chkWKIgnoreSpeedPot: TCheckBox;
      chkWKSidetoneEnable: TCheckBox;
      chkWKPaddleOnlySidetone: TCheckBox;
      chkWKPaddleSwap: TCheckBox;

      btnOK: TButton;
      btnCancel: TButton;

      procedure HandlePortChange(Sender: TObject);
      procedure HandleTestPort(Sender: TObject);
      procedure HandleOK(Sender: TObject);
      procedure HandleCancel(Sender: TObject);
      procedure HandleShow(Sender: TObject);
      procedure HandleClose(Sender: TObject; var Action: TCloseAction);
      procedure HandleCloseQuery(Sender: TObject; var CanClose: boolean);
   private
      FKeyer: TKeyerDefinition;
      FOnDone: TKeyerEditDone;
      (* What the controls held when the keyer was loaded (see IsModified),
        and whether the close question's Save stored the edits. *)
      FCleanSignature: AnsiString;
      FAcceptedOnClose: boolean;
      FPortNote: TPortNote;
      // False until streaming has finished. Assigning a combo's ItemIndex fires
      // OnChange, and the handler would otherwise run against controls that are
      // still nil -- the same guard uRadioEditForm needs, for the same reason.
      FBuilt: boolean;
      (* The Test button's, while it runs (uWinKeyerCheck); it frees itself. *)
      FCheck: TWinKeyerCheckThread;
      (* Runs while the window is open. *)
      FBoxTimer: TTimer;
      FBoxShownPresent: boolean;      (* what the row of the YCCC box says *)
      procedure HandleBoxTimer(Sender: TObject);
      procedure HandleHide(Sender: TObject);
      procedure TestDone(Sender: TObject);
      function TimingEdit(const aTiming: TwkTiming): TEdit;
      function TimingLabel(const aTiming: TwkTiming): TLabel;
      procedure ShowBlankTimings;
      procedure HandleTimingChange(Sender: TObject);

      function SaveForClose: boolean;
      procedure PopulateWinKeyCombos;
      procedure PopulateSidetoneCombo;
      procedure PopulatePortCombo;
      procedure HandlePortListOpening(Sender: TObject);
      procedure AddYCCCBox;
      procedure LoadFromKeyer;
      function SaveToKeyer(out aError: string): boolean;
      procedure UpdateEnabledState;
      procedure ApplyFieldHelp;
      procedure LoadKeyer(const aKeyer: TKeyerDefinition;
                          const aOnDone: TKeyerEditDone);
   public
      constructor Create(AOwner: TComponent); override;
      destructor Destroy; override;
      procedure EditKeyer(const aKeyer: TKeyerDefinition; const aOnDone: TKeyerEditDone);
      (* THE EDITOR AS PART OF ANOTHER WINDOW: loads aKeyer and moves the
        editing panel into aHost, centred.  This form is never shown and its
        buttons are unused; the host collects the result with AcceptEdits. *)
      procedure EditKeyerIn(const aKeyer: TKeyerDefinition;
                            const aHost: TWinControl);
      (* VALIDATE AND WRITE the controls into the keyer -- Save and close
        without the closing.  False, after telling the operator why, when it
        was refused. *)
      function AcceptEdits: boolean;
      (* True when the controls hold something other than what was loaded --
        what Escape, Cancel and the X ask about (MayCloseWithChanges). *)
      function IsModified: boolean;
      (* What the port list says beside a port: who else uses it. *)
      property PortNote: TPortNote read FPortNote write FPortNote;
   end;

implementation

{$R *.lfm}

uses
   Graphics,            // fsItalic
   Dialogs,
   uLCLTranslate,
   uAppStrings,
   utils_text,          // LclText
   uKeyerConfigApply,   // KeyerModeSpellings / SidetoneSpellings -- one vocabulary
   uYCCCSO2R,           // YCCCBoxIsPresent
   uPortAddress,        // DeviceNameFromStoredPort -- reads a pre-ruling SERIAL n
   uAppPaths,           // HelpDir -- where the help catalogues are
   uEmbeddedTranslations, // ActiveUILanguage -- which help catalogue to load
   uCommandHelp,        // TCommandHelp -- every field's tooltip
   uSettingsBinding,    // ApplyCommandHelpHint -- the one tooltip rule
   ComPortEnumerator;

const
   BOX_LOOK_MS = 1000;      (* one look takes about half a millisecond *)

constructor TfrmKeyerEdit.Create(AOwner: TComponent);
var
   timing: TwkTiming;
begin
   // Create, not CreateNew: the inherited constructor finds the resource named
   // for this class and streams the layout in.
   inherited Create(AOwner);

   TranslateForm(Self);

   // Assigned here as well as in the resource: losing them is invisible -- the
   // form still opens and looks right, having silently stopped registering its
   // window handle with the coexistence layer, which is what keyboard handling
   // depends on.
   OnShow       := HandleShow;
   OnClose      := HandleClose;
   OnCloseQuery := HandleCloseQuery;
   OnHide       := HandleHide;
   cbxPort.OnOpening := HandlePortListOpening;
   FBoxTimer := TTimer.Create(Self);
   FBoxTimer.Enabled := False;
   FBoxTimer.Interval := BOX_LOOK_MS;
   FBoxTimer.OnTimer := HandleBoxTimer;

   for timing := Low(TwkTiming) to High(TwkTiming) do
      begin
      TimingEdit(timing).OnChange := HandleTimingChange;
      end;
   FBuilt := True;
   PopulatePortCombo;
   PopulateWinKeyCombos;
   (* IN THE CONSTRUCTOR, not on show: EditKeyerIn moves pnlContent into the
     setup wizard and never shows this form, and the hints travel with the
     controls. *)
   ApplyFieldHelp;
end;

function TfrmKeyerEdit.TimingEdit(const aTiming: TwkTiming): TEdit;
begin
   Result := nil;
   case aTiming of
      wtWeight:          Result := edtWKWeight;
      wtLeadIn:          Result := edtWKLeadIn;
      wtTail:            Result := edtWKTail;
      wtRatio:           Result := edtWKRatio;
      wtFirstExtension:  Result := edtWKFirstExt;
      wtCompensation:    Result := edtWKComp;
      wtSwitchpoint:     Result := edtWKSwitchpoint;
   end;
end;

function TfrmKeyerEdit.TimingLabel(const aTiming: TwkTiming): TLabel;
begin
   Result := nil;
   case aTiming of
      wtWeight:          Result := lblWKWeight;
      wtLeadIn:          Result := lblWKLeadIn;
      wtTail:            Result := lblWKTail;
      wtRatio:           Result := lblWKRatio;
      wtFirstExtension:  Result := lblWKFirstExt;
      wtCompensation:    Result := lblWKComp;
      wtSwitchpoint:     Result := lblWKSwitchpoint;
   end;
end;

(* A BLANK NUMBER SHOWS WHAT IS USED FOR IT, in gray italics (NY4I, 2026-12-25): the
  keyer's own once TR4W has read it, else the standard one TR4W gives it. The box
  stays empty, so nothing is stored for having been shown. *)
procedure TfrmKeyerEdit.ShowBlankTimings;
var
   timing: TwkTiming;
   used: TwkTimings;
   note: string;
   edit: TEdit;
begin
   note := SKeyerBlankStandard;
   if BlankTimings(SelectedTag(cbxPort), used) then
      begin
      note := SKeyerBlankOwn;
      end;
   for timing := Low(TwkTiming) to High(TwkTiming) do
      begin
      edit := TimingEdit(timing);
      if edit.Enabled then
         begin
         edit.TextHint := LclText(IntToStr(used[timing]));
         edit.Hint := edit.Hint + LclText(#13#10#13#10 + note);
         end
      else
         begin
         edit.TextHint := '';
         end;
      HandleTimingChange(edit);
      end;
end;

procedure TfrmKeyerEdit.HandleTimingChange(Sender: TObject);
var
   edit: TEdit;
begin
   edit := Sender as TEdit;
   if edit.Text = '' then
      begin
      edit.Font.Style := edit.Font.Style + [fsItalic];
      end
   else
      begin
      edit.Font.Style := edit.Font.Style - [fsItalic];
      end;
end;

destructor TfrmKeyerEdit.Destroy;
begin
   if FCheck <> nil then
      begin
      FCheck.OnTerminate := nil;      (* it ends by itself and tells nobody *)
      end;
   inherited Destroy;
end;

(* EVERY FIELD'S TOOLTIP, the radio editor's pattern (uRadioEditForm).  The
  WinKeyer settings are the WK commands' own help: the definition's fields are
  what uKeyerConfigApply writes into WinKeySettings, the settings those
  commands set.  The name and the port are the editor's own. *)
procedure TfrmKeyerEdit.ApplyFieldHelp;
var
   help: TCommandHelp;

   (* ONE ROW OF THE TABLE: the field, its caption (nil for a check box, whose
     caption is its own) and the help name.  Both get the same tooltip. *)
   procedure HintFromHelp(const aControl, aCaption: TControl; const aCommand: string);
   begin
      ApplyCommandHelpHint(aControl, help, aCommand);
      ApplyCommandHelpHint(aCaption, help, aCommand);
   end;

begin
   help := TCommandHelp.Create(HelpDir, ActiveUILanguage);
   try
      HintFromHelp(edtName,                 lblName,          'KEYER EDITOR NAME');
      HintFromHelp(cbxPort,                 lblPort,          'KEYER EDITOR PORT');

      // WinKeyer settings
      HintFromHelp(cbxWKKeyerMode,          lblWKKeyerMode,   'WK KEYER MODE');
      HintFromHelp(cbxWKSidetone,           lblWKSidetone,    'WK SIDETONE FREQUENCY');
      HintFromHelp(edtWKWeight,             lblWKWeight,      'WK WEIGHT');
      HintFromHelp(edtWKRatio,              lblWKRatio,       'WK DIT DAH RATIO');
      HintFromHelp(edtWKSwitchpoint,        lblWKSwitchpoint, 'WK PADDLE SWITCHPOINT');
      HintFromHelp(edtWKLeadIn,             lblWKLeadIn,      'WK LEADIN TIME');
      HintFromHelp(edtWKTail,               lblWKTail,        'WK TAIL TIME');
      HintFromHelp(edtWKComp,               lblWKComp,        'WK KEYER COMPENSATION');
      HintFromHelp(edtWKFirstExt,           lblWKFirstExt,    'WK FIRST EXTENSION');
      HintFromHelp(cbxWKRadio1KeyPort, lblWKRadio1KeyPort, 'KEYER EDITOR RADIO 1 KEY PORT');
      HintFromHelp(cbxWKRadio2KeyPort, lblWKRadio2KeyPort, 'KEYER EDITOR RADIO 2 KEY PORT');
      HintFromHelp(chkWKAutospace,          nil,              'WK AUTOSPACE');
      HintFromHelp(chkWKCTSpacing,          nil,              'WK CT SPACING');
      HintFromHelp(chkWKIgnoreSpeedPot,     nil,              'WK IGNORE SPEED POT');
      HintFromHelp(chkWKSidetoneEnable,     nil,              'WK SIDETONE ENABLE');
      HintFromHelp(chkWKPaddleOnlySidetone, nil,              'WK PADDLE ONLY SIDETONE');
      HintFromHelp(chkWKPaddleSwap,         nil,              'WK PADDLE SWAP');
   finally
      help.Free;
   end;
end;

procedure FillKeyPortCombo(const aCombo: TSearchBox);
var
   port: integer;
begin
   ClearComboItems(aCombo);
   for port := 1 to 2 do
      begin
      AddComboItem(aCombo, UnicodeFormat(SWinKeyerPortNumber, [port]), IntToStr(port));
      end;
end;

procedure TfrmKeyerEdit.PopulateWinKeyCombos;
var
   v: string;
begin
   FillKeyPortCombo(cbxWKRadio1KeyPort);
   FillKeyPortCombo(cbxWKRadio2KeyPort);

   // DECLARED BUT NEVER FILLED until 2026-08-21: both of these were read from
   // and selected into, and nothing ever put an item in them, so keyer mode and
   // sidetone frequency were permanently blank and could not be set at all
   // (NY4I).  Built ONCE with the form -- unlike the port list, these two
   // vocabularies cannot change while TR4W is running.
   cbxWKKeyerMode.Items.BeginUpdate;
   try
      ClearComboItems(cbxWKKeyerMode);
      for v in KeyerModeSpellings do
         begin
         AddComboItem(cbxWKKeyerMode, v, v);
         end;
   finally
      cbxWKKeyerMode.Items.EndUpdate;
   end;
end;

(* THE FIRST LINE IS "NONE CHOSEN HERE" (NY4I, 2026-12-24): the way back to the
  keyer's own sidetone, and what a new keyer starts on. Its value is '', as it
  is stored. Filled for each keyer: the line says what was read from it. *)
procedure TfrmKeyerEdit.PopulateSidetoneCombo;
var
   v, own: string;
begin
   own := OwnSidetoneSpelling(SelectedTag(cbxPort));
   if own = '' then
      begin
      own := SKeyerOwnSidetone;
      end
   else
      begin
      own := UnicodeFormat(SKeyerOwnSidetoneRead, [own]);
      end;
   cbxWKSidetone.Items.BeginUpdate;
   try
      ClearComboItems(cbxWKSidetone);
      AddComboItem(cbxWKSidetone, own, '');
      for v in SidetoneSpellings do
         begin
         AddComboItem(cbxWKSidetone, v, v);
         end;
   finally
      cbxWKSidetone.Items.EndUpdate;
   end;
end;

(* THE KEYER IN A YCCC SO2R BOX IS A WINKEYER ON ANOTHER KIND OF PORT (NY4I, issue
  547). Always listed, with the note a COM port gets when it is not there. *)
procedure TfrmKeyerEdit.AddYCCCBox;
var
   shown, note: string;
begin
   shown := SPrefsYCCCBoxHeading;
   FBoxShownPresent := YCCCBoxIsPresent;
   if not FBoxShownPresent then
      begin
      shown := shown + '  ' + TC_PREFS_PORT_NOT_PRESENT;
      end;
   if Assigned(FPortNote) then
      begin
      note := FPortNote(PORT_YCCC_BOX);
      if note <> '' then
         begin
         shown := shown + '  ' + note;
         end;
      end;
   AddComboItem(cbxPort, shown, PORT_YCCC_BOX);
end;

procedure TfrmKeyerEdit.PopulatePortCombo;
var
   enumerator: TComPortEnumerator;
begin
   enumerator := TComPortEnumerator.Create;
   try
      enumerator.Refresh;
      FillSerialPortCombo(cbxPort, enumerator, FPortNote);
      {$IFDEF WINDOWS}
      AddYCCCBox;
      {$ENDIF}
   finally
      enumerator.Free;
   end;
end;

(* WHAT IS PLUGGED IN NOW: a device connected while this window is open is in the list
  the next time it is opened (NY4I, 2026-12-29, a YCCC box shown as not present). *)
procedure TfrmKeyerEdit.HandlePortListOpening(Sender: TObject);
var
   chosen: string;
   modified: boolean;
begin
   modified := IsModified;
   chosen := SelectedTag(cbxPort);
   PopulatePortCombo;
   SelectStoredPort(cbxPort, chosen);
   if not modified then
      begin
      (* "(not present)" gone from the port that was chosen is no edit. *)
      FCleanSignature := ControlValuesSignature(Self);
      end;
end;

(* THE CLOSED BOX FOLLOWS THE YCCC BOX too, as it is plugged in and out (NY4I,
  2026-12-29). An open list is left alone; it is right the next time it opens. *)
procedure TfrmKeyerEdit.HandleBoxTimer(Sender: TObject);
var
   marked: boolean;
begin
   if cbxPort.Popup.IsOpen or
      (not SameDeviceName(SelectedTag(cbxPort), PORT_YCCC_BOX)) or
      (YCCCBoxIsPresent = FBoxShownPresent) then
      begin
      Exit;
      end;
   marked := cbxPort.SelLength > 0;
   HandlePortListOpening(cbxPort);
   if marked then
      begin
      cbxPort.SelectAll;
      end;
end;

procedure TfrmKeyerEdit.HandleHide(Sender: TObject);
begin
   FBoxTimer.Enabled := False;
end;

procedure TfrmKeyerEdit.EditKeyer(const aKeyer: TKeyerDefinition;
                                  const aOnDone: TKeyerEditDone);
begin
   LoadKeyer(aKeyer, aOnDone);
   Show;
   BringToFront;
end;

procedure TfrmKeyerEdit.EditKeyerIn(const aKeyer: TKeyerDefinition;
                                    const aHost: TWinControl);
begin
   LoadKeyer(aKeyer, nil);
   HostPanelIn(pnlContent, aHost);
end;

procedure TfrmKeyerEdit.LoadKeyer(const aKeyer: TKeyerDefinition;
                                  const aOnDone: TKeyerEditDone);
begin
   FKeyer  := aKeyer;
   FOnDone := aOnDone;
   PopulatePortCombo;   // ports may have changed since the form was built
   LoadFromKeyer;
   FCleanSignature := ControlValuesSignature(Self);
   FBoxTimer.Enabled := True;
end;

(* Not SaveToKeyer into a scratch copy: an untouched new keyer has no port,
  does not validate, and would read as changed. *)
function TfrmKeyerEdit.IsModified: boolean;
begin
   Result := (FKeyer <> nil) and (ControlValuesSignature(Self) <> FCleanSignature);
end;

procedure TfrmKeyerEdit.LoadFromKeyer;

   function NumText(const aValue: integer): string;
   begin
      if aValue = WK_FROM_KEYER then
         begin
         Result := '';
         end
      else
         begin
         Result := IntToStr(aValue);
         end;
   end;

begin
   if FKeyer = nil then
      begin
      Exit;
      end;

   edtName.Text := FKeyer.Name;
   (* NORMALISED FIRST.  The combo tags are OS names, so a keyer stored before
     the 2026-09-13 ruling -- holding 'SERIAL 15' -- matched no tag and its
     port showed as unselected, which reads as "no port configured" for a
     keyer that has one.  And a port that is not listed right now -- an
     adapter unplugged -- is ADDED and selected, because SelectByTag's
     fallback is NONE and OK would have written that back.  The same rule
     as the radio editor, from the same routine. *)
   if FKeyer.Kind = kkYCCC then
      begin
      SelectStoredPort(cbxPort, PORT_YCCC_BOX);      (* the type it was, before it was a port *)
      end
   else
      begin
      SelectStoredPort(cbxPort, FKeyer.Port);
      end;

   SelectByTag(cbxWKKeyerMode, FKeyer.WKKeyerMode);
   PopulateSidetoneCombo;
   cbxWKSidetone.SelectValue(Trim(FKeyer.WKSidetoneFrequency));

   edtWKWeight.Text       := NumText(FKeyer.WKWeight);
   edtWKLeadIn.Text       := NumText(FKeyer.WKLeadInTime);
   edtWKTail.Text         := NumText(FKeyer.WKTailTime);
   edtWKRatio.Text        := NumText(FKeyer.WKDitDahRatio);
   edtWKFirstExt.Text     := NumText(FKeyer.WKFirstExtension);
   edtWKComp.Text         := NumText(FKeyer.WKKeyerCompensation);
   edtWKSwitchpoint.Text  := NumText(FKeyer.WKPaddleSwitchpoint);
   SelectByTag(cbxWKRadio1KeyPort, IntToStr(FKeyer.WKRadio1KeyPort));
   SelectByTag(cbxWKRadio2KeyPort, IntToStr(FKeyer.WKRadio2KeyPort));

   chkWKAutospace.Checked          := FKeyer.WKAutospace;
   chkWKCTSpacing.Checked          := FKeyer.WKCTSpacing;
   chkWKIgnoreSpeedPot.Checked     := FKeyer.WKIgnoreSpeedPot;
   chkWKSidetoneEnable.Checked     := FKeyer.WKSidetoneEnable;
   chkWKPaddleOnlySidetone.Checked := FKeyer.WKPaddleOnlySidetone;
   chkWKPaddleSwap.Checked         := FKeyer.WKPaddleSwap;

   UpdateEnabledState;
end;

function TfrmKeyerEdit.SaveToKeyer(out aError: string): boolean;
var
   timing: TwkTiming;
   typed: string;
   value: integer;
begin
   aError := '';
   Result := False;

   if Trim(edtName.Text) = '' then
      begin
      aError := 'The keyer needs a name.';
      Exit;
      end;

   // A device with no port cannot key. Reported here rather than left to fail
   // silently at the hardware, which presents as a fault in the radio.
   if SameText(SelectedTag(cbxPort), PORT_NONE) or (SelectedTag(cbxPort) = '') then
      begin
      aError := 'Choose the port this keyer is connected to.';
      Exit;
      end;

   for timing := Low(TwkTiming) to High(TwkTiming) do
      begin
      typed := Trim(TimingEdit(timing).Text);
      value := StrToIntDef(AnsiString(typed), -1);
      if (typed <> '') and ((value < WK_LOWEST_TIMINGS[timing]) or
                            (value > WK_HIGHEST_TIMINGS[timing])) then
         begin
         aError := UnicodeFormat(SKeyerNumberRange, [string(TimingLabel(timing).Caption),
                                 Integer(WK_LOWEST_TIMINGS[timing]),
                                 Integer(WK_HIGHEST_TIMINGS[timing])]);
         Exit;
         end;
      end;

   FKeyer.Name := Trim(edtName.Text);
   FKeyer.Kind := kkWinKeyer;
   FKeyer.Port := SelectedTag(cbxPort);

   FKeyer.WKKeyerMode         := SelectedTag(cbxWKKeyerMode);
   FKeyer.WKSidetoneFrequency := SelectedTag(cbxWKSidetone);

   FKeyer.WKWeight             := StrToIntDef(Trim(edtWKWeight.Text), WK_FROM_KEYER);
   FKeyer.WKLeadInTime         := StrToIntDef(Trim(edtWKLeadIn.Text), WK_FROM_KEYER);
   FKeyer.WKTailTime           := StrToIntDef(Trim(edtWKTail.Text), WK_FROM_KEYER);
   FKeyer.WKDitDahRatio        := StrToIntDef(Trim(edtWKRatio.Text), WK_FROM_KEYER);
   FKeyer.WKFirstExtension     := StrToIntDef(Trim(edtWKFirstExt.Text), WK_FROM_KEYER);
   FKeyer.WKKeyerCompensation  := StrToIntDef(Trim(edtWKComp.Text), WK_FROM_KEYER);
   FKeyer.WKPaddleSwitchpoint  := StrToIntDef(Trim(edtWKSwitchpoint.Text), WK_FROM_KEYER);
   FKeyer.WKRadio1KeyPort      := StrToIntDef(AnsiString(SelectedTag(cbxWKRadio1KeyPort)), 1);
   FKeyer.WKRadio2KeyPort      := StrToIntDef(AnsiString(SelectedTag(cbxWKRadio2KeyPort)), 2);

   FKeyer.WKAutospace          := chkWKAutospace.Checked;
   FKeyer.WKCTSpacing          := chkWKCTSpacing.Checked;
   FKeyer.WKIgnoreSpeedPot     := chkWKIgnoreSpeedPot.Checked;
   FKeyer.WKSidetoneEnable     := chkWKSidetoneEnable.Checked;
   FKeyer.WKPaddleOnlySidetone := chkWKPaddleOnlySidetone.Checked;
   FKeyer.WKPaddleSwap         := chkWKPaddleSwap.Checked;

   Result := True;
end;

(* GREY WHAT THE KEYER HAS NOT. The box's keyer has no sidetone, no dit/dah ratio, no
  switchpoint and no first extension (its manual, version 1.13); everything else it
  has. Greyed, not hidden, and what is stored stays: the port may change back. *)
procedure TfrmKeyerEdit.UpdateEnabledState;
var
   hasThem: boolean;

   procedure Allow(const aControls: array of TControl);
   var
      c: TControl;
   begin
      for c in aControls do
         begin
         c.Enabled := hasThem;
         if not hasThem then
            begin
            c.Hint := SYCCCKeyerHasNoSetting;
            end;
         end;
   end;

begin
   if not FBuilt then
      begin
      Exit;
      end;
   hasThem := not SameDeviceName(SelectedTag(cbxPort), PORT_YCCC_BOX);
   btnTestPort.Enabled := (FCheck = nil) and hasThem and (SelectedTag(cbxPort) <> '') and
                          (not UnicodeSameText(SelectedTag(cbxPort), PORT_NONE));
   if FCheck = nil then
      begin
      btnTestPort.Caption := LclText(SKeyerTest);
      end
   else
      begin
      btnTestPort.Caption := LclText(SKeyerTesting);
      end;
   ApplyFieldHelp;      (* their own tooltips again *)
   Allow([lblWKSidetone, cbxWKSidetone, chkWKSidetoneEnable, chkWKPaddleOnlySidetone]);
   Allow([lblWKRatio, edtWKRatio, lblWKSwitchpoint, edtWKSwitchpoint, lblWKFirstExt, edtWKFirstExt]);
   ShowBlankTimings;
end;

procedure TfrmKeyerEdit.HandlePortChange(Sender: TObject);
begin
   UpdateEnabledState;      (* does nothing until the form is built *)
end;

(* THE PORT IN THE WINDOW, saved or not (issue 564). *)
procedure TfrmKeyerEdit.HandleTestPort(Sender: TObject);
begin
   if FCheck = nil then
      begin
      FCheck := TWinKeyerCheckThread.Create(SelectedTag(cbxPort), TestDone);
      UpdateEnabledState;
      FCheck.Start;
      end;
end;

procedure TfrmKeyerEdit.TestDone(Sender: TObject);
var
   answered, modified: boolean;
   text, sidetone: string;
begin
   modified := IsModified;
   answered := FCheck.Answered;
   text := FCheck.Text;
   FCheck := nil;
   (* The test read the keyer's own settings. Showing them is no change of the
     operator's. *)
   sidetone := SelectedTag(cbxWKSidetone);
   PopulateSidetoneCombo;
   cbxWKSidetone.SelectValue(sidetone);
   UpdateEnabledState;
   if not modified then
      begin
      FCleanSignature := ControlValuesSignature(Self);
      end;
   if answered then
      begin
      MessageDlg(LclText(text), mtInformation, [mbOK], 0);
      end
   else
      begin
      MessageDlg(LclText(text), mtWarning, [mbOK], 0);
      end;
end;

function TfrmKeyerEdit.AcceptEdits: boolean;
var
   err: string;
begin
   Result := SaveToKeyer(err);
   if not Result then
      begin
      ShowMessage(err);
      end;
end;

procedure TfrmKeyerEdit.HandleOK(Sender: TObject);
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
procedure TfrmKeyerEdit.HandleCancel(Sender: TObject);
begin
   Close;
end;

procedure TfrmKeyerEdit.HandleShow(Sender: TObject);
begin
end;

function TfrmKeyerEdit.SaveForClose: boolean;
begin
   Result := AcceptEdits;
   FAcceptedOnClose := Result;
end;

procedure TfrmKeyerEdit.HandleCloseQuery(Sender: TObject; var CanClose: boolean);
begin
   FAcceptedOnClose := False;
   CanClose := MayCloseWithChanges(IsModified, Caption, SaveForClose, nil);
end;

procedure TfrmKeyerEdit.HandleClose(Sender: TObject; var Action: TCloseAction);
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
