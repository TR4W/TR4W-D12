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
   private
      (* The designed layout, which a resize scales from. *)
      FDesign: TDesignLayout;
      FDesignW, FDesignH: integer;
      FEditingPresets: boolean;
      FPreviewGrid: string;
      FPrefill: TRotatorPrefill;
      procedure PrefillFromCallWindow;
      procedure RefreshStatus;
      procedure RefreshPresetButtons;
      function UpdatePreview(out aHeading: integer): boolean;
      procedure TurnToHeading(aHeading: integer);
      procedure TurnPath(aLongPath: boolean);
      procedure ValidatePresets(Sender: TObject; const aValues: array of AnsiString;
                                var aCanClose: boolean);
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
   SysUtils, Dialogs, LCLType, VC, MainUnit, LogWind, LogStuff,
   uAppStrings, uSettingsModel,
   uTR4WConfigFile, utils_text;

const
   PRESET_COUNT = 8;
   PARK_HEADING = 0;

function ActiveBandName: string;
begin
   Result := BandStringsArrayWithOutSpaces[ActiveBand];
end;

function PresetDestination(aSlot: integer): AnsiString;
begin
   Result := '';
   if (aSlot > 0) and (aSlot <= Settings.Rotator.Presets.Count) then
      begin
      Result := Settings.Rotator.Presets[aSlot - 1];
      end;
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
   RotatorPoll(ActiveBandName);
   RefreshStatus;
   if FPreviewGrid <> Settings.My.ResolvedGrid then
      begin
      DestinationChange(edtDestination);
      end;
end;

procedure TfrmRotator.RefreshStatus;
var
   bandName, headingText: string;
   heading: integer;
   canTurn: boolean;
begin
   bandName := ActiveBandName;
   lblBand.Caption := Format(SRotatorActiveBand, [LclText(bandName)]);
   canTurn := RotatorHasRoute(bandName);
   pnlTurns.Enabled := canTurn;
   pnlPresets.Enabled := canTurn;
   if canTurn then
      begin
      lblRoute.Caption := '';
      end
   else
      begin
      lblRoute.Caption := SRotatorNoRoute;
      end;

   headingText := #$2014;
   heading := RotatorBeamHeading(bandName);
   if heading >= 0 then
      begin
      headingText := IntToStr(RotatorPathHeading(heading, False)) + #$00B0;
      end;
   lblLastHeading.Caption := Format(SRotatorLastCommanded, [LclText(headingText)]);

   // Only what the controller reported; a dash otherwise.
   headingText := #$2014;
   heading := RotatorReadHeading(bandName);
   if heading >= 0 then
      begin
      headingText := IntToStr(heading) + #$00B0;
      end;
   lblCurrentHeading.Caption := Format(SRotatorCurrentHeading, [LclText(headingText)]);
   btnStop.Enabled := RotatorCanStop(bandName);
end;

procedure TfrmRotator.RefreshPresetButtons;
var
   button: TButton;
   destination: AnsiString;
   i: integer;
begin
   for i := 0 to pnlPresets.ControlCount - 1 do
      begin
      button := TButton(pnlPresets.Controls[i]);
      destination := PresetDestination(button.Tag);
      button.Enabled := destination <> '';
      if button.Enabled then
         begin
         button.Caption := destination;
         end
      else
         begin
         button.Caption := Format(SRotatorPreset, [button.Tag]);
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
   if RotatorHasRoute(ActiveBandName) then
      begin
      RotorControl(aHeading);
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
   RotatorStop(ActiveBandName);
   RefreshStatus;
end;

procedure TfrmRotator.PresetClick(Sender: TObject);
begin
   edtDestination.Text := PresetDestination(TButton(Sender).Tag);
   (* The box's own spelling, which is what the next pre-fill compares. *)
   RotatorPrefillPresetShown(FPrefill, UTF8Decode(edtDestination.Text));
   TurnPath(False);
end;

procedure TfrmRotator.ValidatePresets(Sender: TObject; const aValues: array of AnsiString;
                                     var aCanClose: boolean);
var
   i, heading: integer;
   destination: string;
begin
   aCanClose := False;
   for i := Low(aValues) to High(aValues) do
      begin
      destination := Trim(UTF8Decode(aValues[i]));
      if (destination <> '') and
         (ResolveRotatorHeading(destination, Settings.My.ResolvedGrid, heading) = rdsInvalid) then
         begin
         MessageDlg(Format(SRotatorInvalidPreset, [i + 1]), mtWarning, [mbOK], 0);
         Exit;
         end;
      end;
   aCanClose := True;
end;

procedure TfrmRotator.EditPresetsClick(Sender: TObject);
var
   prompts, values: array[1..PRESET_COUNT] of AnsiString;
   presets: TStrings;
   oldPresets: TStringList;
   i: integer;
   accepted, changed, saved: boolean;
begin
   for i := 1 to PRESET_COUNT do
      begin
      prompts[i] := Format(SRotatorPreset, [i]);
      values[i] := PresetDestination(i);
      end;

   FEditingPresets := True;
   try
      accepted := InputQuery(SRotatorEditPresets, prompts, values, ValidatePresets);
   finally
      FEditingPresets := False;
   end;
   if not accepted then
      begin
      Exit;
      end;

   changed := False;
   for i := 1 to PRESET_COUNT do
      begin
      values[i] := LclText(UpperCase(Trim(UTF8Decode(values[i]))));
      if values[i] <> PresetDestination(i) then
         begin
         changed := True;
         end;
      end;
   if not changed then
      begin
      Exit;
      end;

   presets := Settings.Rotator.Presets;
   oldPresets := TStringList.Create;
   try
      oldPresets.Assign(presets);
      saved := False;
      try
         try
            presets.BeginUpdate;
            try
               presets.Clear;
               for i := 1 to PRESET_COUNT do
                  begin
                  presets.Add(values[i]);
                  end;
            finally
               presets.EndUpdate;
            end;
            saved := SaveSettings(TR4WConfigFileName, Settings);
         except
            on E: Exception do
               begin
               if logger <> nil then
                  begin
                  logger.Error('[Rotator] could not save presets (%s)', [E.Message]);
                  end;
               end;
         end;
      finally
         if not saved then
            begin
            presets.Assign(oldPresets);
            end;
      end;
   finally
      oldPresets.Free;
   end;

   if saved then
      begin
      RefreshPresetButtons;
      end
   else
      begin
      MessageDlg(SRotatorPresetSaveFailed, mtError, [mbOK], 0);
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
