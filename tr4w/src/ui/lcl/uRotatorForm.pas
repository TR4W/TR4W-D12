unit uRotatorForm;

{$I ..\..\tr4w.inc}

interface

uses
   Classes, Forms, Controls, StdCtrls, ExtCtrls, uRotatorControl,
   uLCLFormHelpers;   (* TDesignLayout, in the class below *)

type
   TfrmRotator = class(TForm)
      lblBand: TLabel;
      lblCurrentHeading: TLabel;
      lblLastHeading: TLabel;
      lblRoute: TLabel;
      lblDestination: TLabel;
      edtDestination: TEdit;
      lblPreview: TLabel;
      pnlTurns: TPanel;
      btnShort: TButton;
      btnLong: TButton;
      btnPark: TButton;
      pnlPresets: TPanel;
      btnPreset1: TButton;
      btnPreset2: TButton;
      btnPreset3: TButton;
      btnPreset4: TButton;
      btnPreset5: TButton;
      btnPreset6: TButton;
      btnPreset7: TButton;
      btnPreset8: TButton;
      btnEditPresets: TButton;
      btnStop: TButton;
      lblRotatorChoice: TLabel;
      cboRotator: TComboBox;
      tmrRefresh: TTimer;
      procedure HandleCreate(Sender: TObject);
      procedure HandleShow(Sender: TObject);
      procedure HandleHide(Sender: TObject);
      procedure HandleResize(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure RefreshTick(Sender: TObject);
      procedure DestinationChange(Sender: TObject);
      procedure PathClick(Sender: TObject);
      procedure ParkClick(Sender: TObject);
      procedure StopClick(Sender: TObject);
      procedure PresetClick(Sender: TObject);
      procedure EditPresetsClick(Sender: TObject);
      procedure RotatorChoiceSelect(Sender: TObject);
   private
      (* The designed layout, which a resize scales from. *)
      FDesign: TDesignLayout;
      FDesignW, FDesignH: integer;
      FEditingPresets: boolean;
      FPreviewGrid: string;
      FPrefill: TRotatorPrefill;
      (* THE MANUAL OVERRIDE (NY4I, 2026-12-07): the live rotator the operator
        chose, '' for "(by band)".  Per window, not saved.  Every turn, Stop
        and reading in this window concerns that rotator only. *)
      FRotatorName: string;
      (* The live names the selector was last filled from, so the 500 ms
        refresh refills it only when the live set changed. *)
      FListedNames: string;
      procedure RefreshRotatorChoices;
      procedure PrefillFromCallWindow;
      procedure RefreshStatus;
      procedure RefreshPresetButtons;
      function UpdatePreview(out aHeading: integer): boolean;
      procedure TurnToHeading(aHeading: integer);
      procedure TurnPath(aLongPath: boolean);
      function PresetTextWidth(const aText: string): integer;
      function SavePresets(const aLabels, aValues: TStrings): boolean;
   public
      destructor Destroy; override;
      property EditingPresets: boolean read FEditingPresets;
   end;

var
   TR4WRotatorForm: TfrmRotator = nil;

procedure CreateTR4WRotatorWindow;

implementation

{$R *.lfm}

uses
   SysUtils, Math, Dialogs, LCLType, VC, MainUnit, uAppLogger, LogWind, LogStuff,
   uAppStrings, uSettingsModel,
   uRotatorPreset,        (* PresetSlot, PresetTextToFit *)
   uRotatorPresetsForm,   (* EditRotatorPresets *)
   uTR4WConfigFile, utils_text;

const
   PARK_HEADING = 0;

function ActiveBandName: string;
begin
   Result := BandStringsArrayWithOutSpaces[ActiveBand];
end;

destructor TfrmRotator.Destroy;
begin
   if TR4WRotatorForm = Self then
      begin
      TR4WRotatorForm := nil;
      end;
   inherited Destroy;
end;

procedure TfrmRotator.HandleCreate(Sender: TObject);
begin
   Caption := SRotatorWindowTitle;
   lblDestination.Caption := SRotatorDestination;
   btnShort.Caption := SRotatorTurnShort;
   btnLong.Caption := SRotatorTurnLong;
   btnPark.Caption := SRotatorPark;
   btnEditPresets.Caption := SRotatorEditPresets;
   btnStop.Caption := SRotatorStop;
   lblRotatorChoice.Caption := SRotatorChooser;
end;

procedure TfrmRotator.HandleShow(Sender: TObject);
begin
   RefreshPresetButtons;
   PrefillFromCallWindow;
   RefreshStatus;
   DestinationChange(edtDestination);
   ActiveControl := edtDestination;
   tmrRefresh.Enabled := True;
end;

procedure TfrmRotator.HandleHide(Sender: TObject);
begin
   tmrRefresh.Enabled := False;
end;

procedure TfrmRotator.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   CloseAction := caHide;
   CloseTR4WWindow(tw_ROTATORWINDOW_INDEX);
end;

procedure TfrmRotator.HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end
   else if (Key = VK_RETURN) and
           ((ActiveControl = edtDestination) or (Shift * [ssCtrl, ssAlt, ssShift] <> [])) then
      begin
      Key := 0;
      end;
end;

(* Fills the destination from the call window.  It only ever writes the box:
  nothing here turns anything. *)
procedure TfrmRotator.PrefillFromCallWindow;
var
   destination: string;
begin
   if RotatorPrefillDestination(FPrefill, string(CallWindowString),
        UTF8Decode(edtDestination.Text), FEditingPresets, destination) then
      begin
      edtDestination.Text := LclText(destination);
      end;
end;

procedure TfrmRotator.RefreshTick(Sender: TObject);
begin
   // A hidden window asks the rotator nothing.
   if not Visible then
      begin
      Exit;
      end;
   PrefillFromCallWindow;
   RotatorPoll;
   RefreshStatus;
   if FPreviewGrid <> Settings.My.ResolvedGrid then
      begin
      DestinationChange(edtDestination);
      end;
end;

(* THE SELECTOR: '(by band)' then each live rotator.  Refilled only when the
  live set changed; a chosen rotator that is no longer live falls back to
  '(by band)'. *)
procedure TfrmRotator.RefreshRotatorChoices;
var
   names: string;
   i, selected: integer;
begin
   names := '';
   for i := 0 to LiveRotatorCount - 1 do
      begin
      names := names + LiveRotatorName(i) + #10;
      end;
   if (cboRotator.Items.Count > 0) and (names = FListedNames) then
      begin
      Exit;
      end;
   FListedNames := names;

   selected := 0;
   cboRotator.Items.BeginUpdate;
   try
      cboRotator.Items.Clear;
      cboRotator.Items.Add(SRotatorByBand);
      for i := 0 to LiveRotatorCount - 1 do
         begin
         cboRotator.Items.Add(LclText(LiveRotatorName(i)));
         if (FRotatorName <> '') and
            (UpperCase(LiveRotatorName(i)) = UpperCase(FRotatorName)) then
            begin
            selected := i + 1;
            end;
         end;
   finally
      cboRotator.Items.EndUpdate;
   end;
   if selected = 0 then
      begin
      FRotatorName := '';
      end;
   cboRotator.ItemIndex := selected;
end;

procedure TfrmRotator.RotatorChoiceSelect(Sender: TObject);
begin
   if cboRotator.ItemIndex <= 0 then
      begin
      FRotatorName := '';
      end
   else
      begin
      FRotatorName := LiveRotatorName(cboRotator.ItemIndex - 1);
      end;
   RefreshStatus;
end;

procedure TfrmRotator.RefreshStatus;
var
   bandName, headingText, rotatorNames: string;
   bandCaption: TTranslateString;
   heading: integer;
   canTurn: boolean;
begin
   RefreshRotatorChoices;
   bandName := ActiveBandName;
   bandCaption := Format(SRotatorActiveBand, [LclText(bandName)]);
   (* WHICH CONTROLLER a button will move, after the band: the chosen one, or
     those with an antenna for the band.  The name is the operator's own, so it
     needs no translation. *)
   if FRotatorName <> '' then
      begin
      rotatorNames := FRotatorName;
      end
   else
      begin
      rotatorNames := RotatorNamesFor(bandName);
      end;
   if rotatorNames <> '' then
      begin
      bandCaption := Format('%s  -  %s', [bandCaption, LclText(rotatorNames)]);
      end
   else if LiveRotatorCount > 0 then
      begin
      (* BY BAND, AND NO ANTENNA SERVES IT: a turn here would turn nothing.  The
        buttons stay enabled, because choosing a rotator above makes them work. *)
      bandCaption := Format(SRotatorNoAntennaChoose, [LclText(bandName)]);
      end;
   lblBand.Caption := bandCaption;
   canTurn := RotatorHasRoute;
   pnlTurns.Enabled := canTurn;
   pnlPresets.Enabled := canTurn;
   if canTurn then
      begin
      (* THE LAST TURN ALSO MOVED THE OTHER RADIO'S BEAM: said here on every such
        turn, and once on the main window's notice line. *)
      lblRoute.Caption := LclText(RotatorSharedBandWarning);
      end
   else
      begin
      lblRoute.Caption := SRotatorNoRoute;
      end;

   headingText := #$2014;
   heading := RotatorBeamHeading(bandName, FRotatorName);
   if heading >= 0 then
      begin
      headingText := IntToStr(RotatorPathHeading(heading, False)) + #$00B0;
      end;
   lblLastHeading.Caption := Format(SRotatorLastCommanded, [LclText(headingText)]);

   // Only what the controller reported; a dash otherwise.
   headingText := #$2014;
   heading := RotatorReadHeading(bandName, FRotatorName);
   if heading >= 0 then
      begin
      headingText := IntToStr(heading) + #$00B0;
      end;
   lblCurrentHeading.Caption := Format(SRotatorCurrentHeading, [LclText(headingText)]);
   btnStop.Enabled := RotatorCanStop(bandName, FRotatorName);
end;

(* In the font of the preset buttons, which all have one. *)
function TfrmRotator.PresetTextWidth(const aText: string): integer;
begin
   Result := TextWidthInFont(btnPreset1.Font, LclText(aText));
end;

(* The label and the value of each preset, in the room a button has now: asked
  again at every resize, because the font grows with the window. *)
procedure TfrmRotator.RefreshPresetButtons;
const
   BUTTON_CHROME_96 = 26;   (* the least a button needs beside its text *)
var
   button: TButton;
   presetLabel, value, shown: string;
   i, columns, room, chrome, ignored: integer;
begin
   (* What THIS desktop's buttons need beside their text, from one whose caption
     never changes. Before the window exists there is no answer, only the floor. *)
   ControlPreferredSize(btnEditPresets, chrome, ignored);
   chrome := Max(Scale96ToForm(BUTTON_CHROME_96),
                 chrome - TextWidthInFont(btnEditPresets.Font, btnEditPresets.Caption));
   columns := pnlPresets.ChildSizing.ControlsPerLine;
   room := (pnlPresets.ClientWidth -
            (columns - 1) * pnlPresets.ChildSizing.HorizontalSpacing) div columns - chrome;

   for i := 0 to pnlPresets.ControlCount - 1 do
      begin
      button := TButton(pnlPresets.Controls[i]);
      presetLabel := PresetSlot(Settings.Rotator.PresetLabels, button.Tag);
      value := PresetSlot(Settings.Rotator.Presets, button.Tag);
      button.Enabled := value <> '';
      if button.Enabled then
         begin
         shown := PresetTextToFit(presetLabel, value, room, PresetTextWidth);
         (* An '&' in a label is the letter, not a key. *)
         button.Caption := LclText(UnicodeStringReplace(shown, '&', '&&', [rfReplaceAll]));
         button.Hint := LclText(PresetText(presetLabel, value));
         button.ShowHint := shown <> PresetText(presetLabel, value);
         end
      else
         begin
         button.Caption := Format(SRotatorPreset, [button.Tag]);
         button.ShowHint := False;
         end;
      end;
end;

function TfrmRotator.UpdatePreview(out aHeading: integer): boolean;
var
   destination: string;
   status: TRotatorDestinationStatus;
begin
   destination := Trim(UTF8Decode(edtDestination.Text));
   FPreviewGrid := Settings.My.ResolvedGrid;
   status := ResolveRotatorHeading(destination, FPreviewGrid, aHeading);
   Result := status = rdsReady;
   btnShort.Enabled := Result;
   btnLong.Enabled := Result;
   case status of
      rdsReady:
         begin
         lblPreview.Caption := Format(SRotatorPathPreview,
           [RotatorPathHeading(aHeading, False), RotatorPathHeading(aHeading, True)]);
         end;
      rdsNeedsGrid:
         begin
         lblPreview.Caption := SRotatorMissingGrid;
         end;
      rdsInvalid:
         begin
         if destination = '' then
            begin
            lblPreview.Caption := '';
            end
         else
            begin
            lblPreview.Caption := SRotatorInvalidDestination;
            end;
         end;
      end;
end;

procedure TfrmRotator.DestinationChange(Sender: TObject);
var
   heading: integer;
begin
   if not (csLoading in ComponentState) then
      begin
      UpdatePreview(heading);
      end;
end;

procedure TfrmRotator.TurnToHeading(aHeading: integer);
begin
   if RotatorHasRoute then
      begin
      RotorControl(aHeading, FRotatorName);
      end;
   RefreshStatus;
end;

procedure TfrmRotator.TurnPath(aLongPath: boolean);
var
   heading: integer;
begin
   if UpdatePreview(heading) then
      begin
      TurnToHeading(RotatorPathHeading(heading, aLongPath));
      end;
end;

procedure TfrmRotator.PathClick(Sender: TObject);
begin
   TurnPath(Sender = btnLong);
end;

procedure TfrmRotator.ParkClick(Sender: TObject);
begin
   TurnToHeading(PARK_HEADING);
end;

procedure TfrmRotator.StopClick(Sender: TObject);
begin
   RotatorStop(ActiveBandName, FRotatorName);
   RefreshStatus;
end;

procedure TfrmRotator.PresetClick(Sender: TObject);
begin
   edtDestination.Text := LclText(PresetSlot(Settings.Rotator.Presets, TButton(Sender).Tag));
   (* The box's own spelling, which is what the next pre-fill compares. *)
   RotatorPrefillPresetShown(FPrefill, UTF8Decode(edtDestination.Text));
   TurnPath(False);
end;

(* Both lists, or neither: what could not be saved is put back. *)
function TfrmRotator.SavePresets(const aLabels, aValues: TStrings): boolean;
var
   oldLabels, oldValues: TStringList;
begin
   Result := False;
   oldLabels := TStringList.Create;
   oldValues := TStringList.Create;
   try
      oldLabels.Assign(Settings.Rotator.PresetLabels);
      oldValues.Assign(Settings.Rotator.Presets);
      try
         Settings.Rotator.PresetLabels.Assign(aLabels);
         Settings.Rotator.Presets.Assign(aValues);
         Result := SaveSettings(TR4WConfigFileName, Settings);
      except
         on E: Exception do
            begin
            if logger <> nil then
               begin
               logger.Error('[Rotator] could not save presets (%s)', [E.Message]);
               end;
            end;
      end;
      if not Result then
         begin
         Settings.Rotator.PresetLabels.Assign(oldLabels);
         Settings.Rotator.Presets.Assign(oldValues);
         end;
   finally
      oldValues.Free;
      oldLabels.Free;
   end;
end;

procedure TfrmRotator.EditPresetsClick(Sender: TObject);
var
   labels, values: TStringList;
   changed: boolean;
begin
   labels := TStringList.Create;
   values := TStringList.Create;
   try
      labels.Assign(Settings.Rotator.PresetLabels);
      values.Assign(Settings.Rotator.Presets);
      FEditingPresets := True;
      try
         changed := EditRotatorPresets(labels, values);
      finally
         FEditingPresets := False;
      end;
      if not changed then
         begin
         Exit;
         end;
      if SavePresets(labels, values) then
         begin
         RefreshPresetButtons;
         end
      else
         begin
         MessageDlg(SRotatorPresetSaveFailed, mtError, [mbOK], 0);
         end;
   finally
      values.Free;
      labels.Free;
   end;
end;

(* EVERYTHING SCALES WITH THE WINDOW, as the radio panels do.  The designed
  size is the floor (the .lfm constraints), so every button stays in view. *)
procedure TfrmRotator.HandleResize(Sender: TObject);
begin
   if Length(FDesign) = 0 then
      begin
      Exit;      (* before the design was captured *)
      end;
   ApplyLayoutScale(Self, FDesign, FDesignW, FDesignH, 100);
   RefreshPresetButtons;
end;

procedure CreateTR4WRotatorWindow;
begin
   if TR4WRotatorForm = nil then
      begin
      TR4WRotatorForm := TfrmRotator.Create(Application);
      (* Now, while it is at its designed size: a saved size comes later. *)
      CaptureDesignLayout(TR4WRotatorForm, TR4WRotatorForm.FDesign,
                          TR4WRotatorForm.FDesignW, TR4WRotatorForm.FDesignH);
      LeaveFormUnowned(TR4WRotatorForm);
      end;
end;

end.
