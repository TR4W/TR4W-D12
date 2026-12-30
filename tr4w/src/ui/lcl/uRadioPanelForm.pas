unit uRadioPanelForm;

{ THE RADIO 1 / RADIO 2 PANELS, AS ONE LCL FORM WITH TWO INSTANCES.

  Two instances of one form, like the dupe sheets and the five multiplier
  windows -- an SO2R station has both open at once.

  THE HARD PART WAS NOT THE CONTROLS, IT WAS THAT COLOUR MEANT STATE.

  The dialog's WM_CTLCOLORSTATIC asked IsWindowEnabled(RIT/XIT/SPLIT) and
  returned a yellow brush when the control was ENABLED, and returned light blue
  for whichever panel belonged to ActiveRadioPtr.  So EnableWindow was doing two
  jobs: recording whether the rig has RIT on, and making the label yellow.  An
  LCL label has no such coupling -- Enabled greys the text and nothing else --
  so the flag is explicit state here and the colour follows from it.

  That is a behaviour-preserving change no compiler can check, which is why it
  is spelled out, and why it is in the bench queue.

  THE WRITES STILL ARRIVE FROM THE RADIO'S READING THREAD, through uPanelUpdate
  exactly as before.  This unit installs two hooks so a marshalled update lands
  on a form control instead of going out as SetDlgItemTextA / EnableWindow.
  Nothing in uRadioPolling changed for this: it still posts (panel, control id),
  the coalescing is still keyed on that pair, and the panel handle is the form's
  own Handle so those keys stay valid. }

{$I ..\..\tr4w.inc}

interface

uses
   Classes, SysUtils, LCLType, Forms, Controls, StdCtrls, Buttons, ExtCtrls, Graphics, VC,
  uTR4WStrings,
  uElementPanel,     (* TTextPanel *)
  uLCLFormHelpers;   { TDesignLayout -- named in the class declaration below,
                       so it belongs here rather than in the implementation }

type
   TfrmRadioPanel = class(TForm)
      lblVFOACaption: TPanel;
      lblVFOBCaption: TPanel;
      (* TTextPanel: the inactive VFO's readout is disabled, and still read. *)
      lblVFOA: TTextPanel;
      lblVFOB: TTextPanel;
      lblModeA: TPanel;
      lblModeB: TPanel;
      lblRITFreq: TPanel;
      lblRIT: TPanel;
      lblXIT: TPanel;
      lblSplit: TPanel;
      lblStatus: TPanel;
      btnSpectrum: TSpeedButton;
      lblActive: TLabel;
      pnlTransmit: TPanel;
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleResize(Sender: TObject);
      procedure SpectrumClick(Sender: TObject);
      procedure UpdateSpectrumButton;
      procedure HandleKeyDown(Sender: TObject; var Key: word;
                              Shift: TShiftState);
   private
      FSlot: integer;
      FSpectrumTimer: TTimer;
      FFlagOn: array[0..2] of boolean;
      { The layout as DESIGNED, recorded once before anything scales it --
        see CaptureDesignLayout for why it cannot be re-derived later. }
      FDesign: TDesignLayout;
      FDesignW, FDesignH: integer;
      procedure SpectrumTimerTick(Sender: TObject);
      procedure DrawnColorsChanged(Sender: TObject);
      procedure ApplyInk;
   protected
      procedure Loaded; override;
   public
      { Called once, at construction, while the form is still at its designed
        size -- see CreateTR4WRadioPanelWindow. }
      procedure CaptureDesign;
      { The three flags that used to be a control's Enabled state.  aIndex is
        0 = RIT, 1 = XIT, 2 = SPLIT. }
      procedure SetFlag(const aIndex: integer; const aOn: boolean);

      { Light blue when this panel belongs to the active radio, as
        WM_CTLCOLORDLG did. }
      (* And the "Active" label on that panel only (uRadioPanelState). *)
      procedure SyncActiveTint;

      (* The transmit box: TX or INH for THIS radio, active or not. *)
      procedure SyncTransmit;

      (* The active VFO's readout keeps its designed bold and the other one
        drops to regular -- see uRadioPanelState. Asks the two readouts'
        Enabled, which IS the rig's VFO A/B state on this form. *)
      procedure SyncVFOWeights;

      property Slot: integer read FSlot write FSlot;
   end;

procedure CreateTR4WRadioPanelWindow(const aID: WindowsType);
function RadioPanelForm(const aID: WindowsType): TfrmRadioPanel;

{ Repaint both panels' active-radio tint.  Replaces the pair of InvalidateRect
  calls that made WM_CTLCOLORDLG run again. }
procedure RadioPanelsRefreshActive;

(* Both panels' transmit boxes, as the radios are now. Main thread. *)
procedure RadioPanelsSyncTransmit;

{ Open one radio's panadapter, by SLOT.  Public because the start-up restore
  must be able to reopen a window whose radio panel is not itself open.  False
  means the radio cannot supply a spectrum right now. }
function OpenPanadapterForSlot(const aSlot: integer): boolean;

implementation

{$R *.lfm}

uses
   (* FIRST, so nothing below is shadowed by one of uAppStrings' many names --
     a later unit in a uses list wins an identifier clash. *)
   uAppStrings,         (* SRadioPanelActive, SRadioPanelActiveName *)
   uTXInhibitView,      (* RadioTransmitShown *)
   uRemMultWorkState,   (* ReadableTextOn *)
   uRadioPanelState,    (* the active-radio label and VFO weight rules *)
   uDrawingDark,        (* WatchDrawingDark *)
   uDrawnColors,        (* RoleColor, DrawnFill -- light or dark, issue 408 *)
   MainUnit,
   LOGRADIO,
   uFactoryRadioBase,   { rcSpectrum / SpectrumAvailable -- the two radio gates }
   uPanadapterForm,     { ShowPanadapterWindow }
   uPanelUpdate;   { uLCLFormHelpers is in the INTERFACE uses -- TDesignLayout
                     is named in the class declaration }

var
   GForms: array[1..2] of TfrmRadioPanel = (nil, nil);

function SlotOf(const aID: WindowsType): integer;
begin
   if aID = tw_RADIOINTERFACEWINDOW2_INDEX then
      begin
      Result := 2;
      end
   else
      begin
      Result := 1;
      end;
end;

function FlagLabel(const aForm: TfrmRadioPanel; const aIndex: integer): TPanel;
begin
   case aIndex of
     0: Result := aForm.lblRIT;
     1: Result := aForm.lblXIT;
   else
     Result := aForm.lblSplit;
   end;
end;

{ THE WAY INTO THE PANADAPTER, and the reason it is a button here rather than a
  menu item (PANADAPTER_LCL_DESIGN.md 12.1).

  IT BELONGS TO THE RADIO WHOSE SPECTRUM IT IS.  With two radios open there is
  no question which one a click means -- a Windows-menu item would have to ask,
  or guess from ActiveRadioPtr.

  AND IT HIDES ITSELF RATHER THAN GREYING.  A greyed control says "not now"; an
  absent one says "not this radio".  A K4 on a serial link has no spectrum
  stream at all -- the stream is a second UDP socket, CAT port + 1 -- so there
  is nothing an operator could do to enable it here, and offering a dead control
  invites the support case.  SpectrumAvailable is the instance answer;
  Supports(rcSpectrum) is the model one.  BOTH are asked, because a model that
  CAN is not the same fact as a connection that DOES.

  STILL MISSING, and deliberately: the operator's own enable/disable
  (PANADAPTER_LCL_DESIGN.md 12.3, a csJSON per-radio flag) and the
  IsSpectrumActive in MainUnit that would ask all three gates in ONE place.
  Until that exists this button asks the two gates the radio can answer, which
  is why the test lives here and not in a shared helper -- when the third gate
  arrives, both this and the menu item must move to it together or they will
  drift. }
procedure TfrmRadioPanel.UpdateSpectrumButton;
var
   rig: RadioPtr;
   obj: TFactoryRadioBase;
begin
   btnSpectrum.Visible := False;

   if FSlot = 2 then
      begin
      rig := @Radio2;
      end
   else
      begin
      rig := @Radio1;
      end;

   obj := rig^.tFactoryObject;
   if obj = nil then
      begin
      Exit;
      end;

   (* AND ONLY WHILE THE RADIO IS CONNECTED (2026-11-23). A K4 configured on its
     network address answered SpectrumAvailable whether or not it was on:
     NY4I's K4 was powered off and the panel still offered a Spectrum that could
     only open an empty window. RadioPanelsRefreshActive runs on a connect and a
     drop, so the button follows. *)
   btnSpectrum.Visible := obj.Supports(rcSpectrum) and obj.SpectrumAvailable and
                          obj.IsConnected;
end;

{ OPEN ONE RADIO'S PANADAPTER.  Takes the SLOT rather than reading it off a
  form, because the start-up restore has to be able to reopen a window whose
  radio panel is not itself open.  Returns False when the radio cannot supply a
  spectrum, so the caller can say so rather than doing nothing visible. }
function OpenPanadapterForSlot(const aSlot: integer): boolean;
var
   rig: RadioPtr;
   caption: string;
begin
   Result := False;

   if aSlot = 2 then
      begin
      rig := @Radio2;
      end
   else
      begin
      rig := @Radio1;
      end;

   if rig^.tFactoryObject = nil then
      begin
      Exit;
      end;

   if not (rig^.tFactoryObject.Supports(rcSpectrum)
           and rig^.tFactoryObject.SpectrumAvailable) then
      begin
      Exit;
      end;

   (* THE SAME NAME THE PANEL ITSELF CARRIES -- "Radio 1 K4D-278" -- so the
     panadapter title reads "Panadapter - Radio 1 K4D-278". Not built the same
     way any more but BY the same routine (MainUnit.RadioWindowTitle): this was
     a copy of the panel's, and the '&'-stripping fix of 2026-11-03 would have had
     to land in both. *)
   caption := RadioWindowTitle(aSlot);

   { ONE PANADAPTER PER RADIO -- this panel's own slot.  Two K4s on an SO2R
     station get two windows; before 2026-08-26 the second STOLE the first,
     because a single global form was re-attached to whichever radio asked
     last. }
   { THE RADIO NAMES ITS OWN SOURCE, and this is NOT a label -- the window
     filters frames on equality against it (TfrmPanadapter.AcceptFrame).  A
     mismatch is not a wrong caption, it is a filter that matches nothing and a
     window that waits forever with nothing logged.

     THIS USED TO BE THE LITERAL 'A' and that was correct for exactly as long
     as the K4 was the only producer.  A K4 streams several pans down one
     socket and stamps each 'A', 'B' or 'Y'; a network Icom stamps its scope id,
     which is a NUMBER.  So the constant that worked for one family would have
     opened an Icom panadapter that connected, streamed, decoded, and drew
     nothing at all -- the worst shape of failure this seam can produce.

     RADIO 1 AND RADIO 2 ARE DIFFERENT RADIOS, not two sources of one rig, so
     each asks its own object for its own primary source. }
   ShowPanadapterWindow(aSlot, rig^.tFactoryObject,
                        rig^.tFactoryObject.PrimarySpectrumSourceId, caption);
   Result := True;
end;

procedure TfrmRadioPanel.SpectrumClick(Sender: TObject);
begin
   OpenPanadapterForSlot(FSlot);
end;

procedure TfrmRadioPanel.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   CloseAction := caHide;
   if FSlot = 2 then
      begin
      CloseTR4WWindow(tw_RADIOINTERFACEWINDOW2_INDEX);
      end
   else
      begin
      CloseTR4WWindow(tw_RADIOINTERFACEWINDOW1_INDEX);
      end;
end;

{ ESCAPE CLOSES IT.  A Win32 DialogBox did this for free; a TForm does not. }
procedure TfrmRadioPanel.HandleKeyDown(Sender: TObject; var Key: word;
                                       Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end;
end;

procedure TfrmRadioPanel.SetFlag(const aIndex: integer; const aOn: boolean);
var
   lab: TPanel;
begin
   if (aIndex < 0) or (aIndex > 2) then
      begin
      Exit;
      end;

   FFlagOn[aIndex] := aOn;
   lab := FlagLabel(Self, aIndex);

   // YELLOW WHEN SET, the form's own background when not.  The dialog got this
   // by returning a yellow brush from WM_CTLCOLORSTATIC for an ENABLED control.
   //
   // ParentColor RATHER THAN COPYING Color, which is what the TLabel version
   // did.  A copy goes stale: SyncActiveTint repaints the FORM when the active
   // radio changes, and a flag that was off still held the tint from before.
   // Parented, it follows for free.
   if aOn then
      begin
      lab.ParentColor := False;
      lab.Color := RoleColor(crFlagSet);
      end
   else
      begin
      lab.ParentColor := True;
      end;
end;

procedure TfrmRadioPanel.SyncActiveTint;
var
   mine: boolean;
   activeSlot: integer;
   i: integer;
begin
   activeSlot := 0;
   if ActiveRadioPtr = @Radio1 then
      begin
      activeSlot := 1;
      end
   else if ActiveRadioPtr = @Radio2 then
      begin
      activeSlot := 2;
      end;

   mine := RadioPanelShowsActive(FSlot, activeSlot);

   if mine then
      begin
      Color := DrawnFill(trLightBlue);
      end
   else
      begin
      Color := RoleColor(crControl);
      end;

   (* THE "ACTIVE" LABEL SAYS IN WORDS WHAT THE TINT SAYS IN COLOUR, so the
     cue no longer rests on colour alone. The CAPTION is emptied on the other
     panel rather than the label hidden: ApplyContentMinimumSize skips an
     invisible control and runs only when the panel opens, so a label made
     visible by a later SO2R swap could fall outside the window's minimum.
     A resourcestring is 8-bit and goes onto the caption directly.

     AccessibleName reaches nothing on win32, gtk2 or cocoa today (lcl-ui,
     issue 278); it is set so the label is named the day it does. *)
   if mine then
      begin
      lblActive.Caption := SRadioPanelActive;
      lblActive.AccessibleName := SRadioPanelActiveName;
      end
   else
      begin
      lblActive.Caption := '';
      lblActive.AccessibleName := '';
      end;

   // The unset flags take their colour FROM the form, so they must be redone
   // when it changes.  Reapplied from the STORED state, never read back off the
   // control -- reading it back is what made colour and state the same thing.
   for i := 0 to 2 do
      begin
      SetFlag(i, FFlagOn[i]);
      end;
   ApplyInk;
end;

(* THE TEXT THAT READS ON EACH CONTROL'S OWN BACKGROUND. Light, every one keeps
  what the form was designed with, and nothing is written. *)
procedure TfrmRadioPanel.ApplyInk;
var
   i: integer;

   procedure SetInk(const aFont: TFont; const aInk: TColor);
   begin
      if aFont.Color <> aInk then
         begin
         aFont.Color := aInk;
         end;
   end;

begin
   for i := 0 to ControlCount - 1 do
      begin
      if Controls[i] = lblStatus then
         begin
         SetInk(lblStatus.Font, DrawnTextOn(lblStatus.Color, RoleColor(crErrorText)));
         end
      else if Controls[i] = pnlTransmit then
         begin
         SyncTransmit;      (* its colors go with what it says *)
         end
      else if Controls[i] is TPanel then
         begin
         SetInk(TPanel(Controls[i]).Font, DrawnTextOn(Controls[i].Color, clDefault));
         end
      else if Controls[i] is TLabel then
         begin
         SetInk(TLabel(Controls[i]).Font, DrawnTextOn(Color, clDefault));
         end;
      end;
end;

procedure TfrmRadioPanel.Loaded;
begin
   inherited Loaded;
   pnlTransmit.Hint := SHintRadioTransmit;
   pnlTransmit.ShowHint := True;
end;

procedure TfrmRadioPanel.SyncTransmit;
var
   rig: RadioPtr;
   shown: TRadioPanelTransmit;
   caption: TCaption;      (* 8-bit, as the resourcestrings are *)

   procedure Paint(const aBack, aInk: TColor);
   begin
      pnlTransmit.ParentColor := False;
      pnlTransmit.Color := aBack;
      pnlTransmit.Font.Color := aInk;
   end;

begin
   rig := @Radio1;
   if FSlot = 2 then
      begin
      rig := @Radio2;
      end;

   caption := SDigitalTxCaption;      (* always, as RIT and SPLIT: the color says *)
   shown := RadioTransmitShown(rig);
   case shown of
      rptTransmitting:
         begin
         Paint(DrawnFill(trRed), clWhite);
         end;
      rptInhibitedKeyed:
         begin
         caption := STXInhibitedIndicator;
         Paint(DrawnAlertFill,
               TColor(ReadableTextOn(longint(ColorToRGB(DrawnAlertFill)))));
         end;
      else
         begin
         if shown = rptInhibited then
            begin
            caption := STXInhibitedIndicator;
            end;
         pnlTransmit.ParentColor := True;
         pnlTransmit.Font.Color := DrawnTextOn(Color, clDefault);
         end;
      end;
   pnlTransmit.Caption := caption;
end;

procedure RadioPanelsSyncTransmit;
var
   i: integer;
begin
   for i := Low(GForms) to High(GForms) do
      begin
      if GForms[i] <> nil then
         begin
         GForms[i].SyncTransmit;
         end;
      end;
end;

procedure TfrmRadioPanel.DrawnColorsChanged(Sender: TObject);
begin
   SyncActiveTint;
end;

(* THE RIG'S VFO A/B, AS WEIGHT. Kept off the active-radio path on purpose:
  the tint and the "Active" label are the STATION's radio, this is the RIG's
  VFO, and the two must never be read as one cue.

  The state is asked of the controls -- PanelEnableToForm has just set the
  readout's Enabled from the polling thread's VFO post -- so there is no field
  beside them to fall out of step. Only the STYLE is set: the scaler owns
  Font.Height and rewrites it on every resize, and leaves the style alone. *)
procedure TfrmRadioPanel.SyncVFOWeights;

   procedure ApplyWeight(const aReadout: TPanel; const aBold: boolean);
   begin
      if aBold then
         begin
         aReadout.Font.Style := [fsBold];
         end
      else
         begin
         aReadout.Font.Style := [];
         end;
   end;

begin
   ApplyWeight(lblVFOA, VFOReadoutIsBold(lblVFOA.Enabled, lblVFOB.Enabled));
   ApplyWeight(lblVFOB, VFOReadoutIsBold(lblVFOB.Enabled, lblVFOA.Enabled));
end;

procedure RadioPanelsRefreshActive;
var
   i: integer;
begin
   for i := 1 to 2 do
      begin
      if GForms[i] <> nil then
         begin
         GForms[i].SyncActiveTint;
         // A radio connecting or dropping is exactly when "is there a spectrum
         // stream" changes its answer, and this already runs then.
         GForms[i].UpdateSpectrumButton;
         end;
      end;
end;

{ ------------------------------------------------ the uPanelUpdate hooks --- }

{ Resolve a control id to one of this form's labels.  The ids are the dialog's,
  unchanged, because uRadioPolling still posts them and the coalescing cache is
  keyed on them. }
function LabelFor(const aForm: TfrmRadioPanel;
                  const aControlId: integer): TPanel;
begin
   case aControlId of
     102: Result := aForm.lblVFOA;
     104: Result := aForm.lblVFOB;
     105: Result := aForm.lblModeA;
     106: Result := aForm.lblModeB;
     120: Result := aForm.lblRITFreq;
     130: Result := aForm.lblStatus;
   else
     Result := nil;
   end;
end;

(* THE PANEL FOR A SLOT.

  Was FormForSlot: a loop over both forms comparing Handle against an HWND
  that MainUnit had taken FROM one of these very forms and stored on the radio
  record. A slot is the identity that round trip was carrying. *)
function FormForSlot(const aSlot: integer): TfrmRadioPanel;
begin
   Result := nil;
   if (aSlot >= 1) and (aSlot <= 2) then
      begin
      Result := GForms[aSlot];
      end;
end;

{ Whether a slot has an open panel -- see uPanelUpdate.PanelOpenHook. }
function PanelSlotIsOpen(const aPanel: integer): boolean;
begin
   Result := FormForSlot(aPanel) <> nil;
end;

(* READ THE CONDITION THIS RADIO IS IN, RATHER THAN WAIT TO BE TOLD.

  NY4I, bench, 2026-09-26: "i opened radio 2 window AFTER I stated the program
  and received the status message. The newly opened radio 2 window does not have
  the AUTH FAILED like radio 1 which was open.  Upon opening a radio window,
  should it check the status?"

  IT SHOULD, AND THIS IS THE SAME ROOT SHAPE AS THE DEFECT 62e6781b FIXED.  A
  status is a CONDITION, not an event; a view that is only ever PUSHED to shows
  nothing if it was not open when the push happened, and for Radio 2 it never
  was -- tRadioPanelSlot is 0 while the panel is closed, so not one update was
  even posted for it.

  SO THE PANEL ASKS, AND IT ASKS THE ONE PLACE THAT KNOWS.
  LOGRADIO.RadioPanelStatusText reads uPanelUpdate's coalescing cache -- the
  same cache SetRadioStatus wrote and the same one ClearRadioLinkFailure
  interrogates.  There is no second copy of the fact and no field on this form
  remembering it; a boolean beside a control saying what the control could be
  asked was RadioObject.LinkFailureShown, and it was deleted for that.

  THROUGH PanelTextToForm, THE SAME ROUTINE A PUSH LANDS IN.  Not PostPanelText
  -- that would coalesce against whatever the cache holds for this label, and it
  would marshal from the main thread to the main thread.  But not a direct
  assignment either: one routine resolves a control id to a label and writes it,
  and a second assignment beside it is a second place to change when that label
  does.

  THE OTHER LABELS ARE NOT DONE HERE, and that is not an omission.  VFO A/B,
  the modes and RIT are pushed by the polling thread on EVERY poll, so a panel
  opened while the radio is connected fills in within one poll interval (10 ms
  to a few hundred); a radio that is NOT connected has no frequency, and a blank
  VFO row is the correct reading of that.  The link status is the one fact with
  no poll behind it -- it is written once when the condition changes. *)
procedure SyncPanelStatusFromCondition(const aSlot: integer); forward;

function PanelTextToForm(const aPanel: integer; const aControlId: integer;
                         const aText: string): boolean;
var
   f: TfrmRadioPanel;
   lab: TPanel;
begin
   Result := False;
   f := FormForSlot(aPanel);
   if f = nil then
      begin
      Exit;
      end;

   lab := LabelFor(f, aControlId);
   if lab = nil then
      begin
      Exit;
      end;

   lab.Caption := aText;
   Result := True;
end;

procedure SyncPanelStatusFromCondition(const aSlot: integer);
var
   rig: RadioPtr;
begin
   if FormForSlot(aSlot) = nil then
      begin
      Exit;
      end;

   if aSlot = 2 then
      begin
      rig := @Radio2;
      end
   else
      begin
      rig := @Radio1;
      end;

   (* 130 IS lblStatus -- LabelFor's own spelling, and the id uRadioPolling
     posts.  PanelTextToForm resolves it and writes the label. *)
   PanelTextToForm(aSlot, 130, RadioPanelStatusText(rig));
end;


{ THE THREE FLAGS, and the two VFO rows.

  121/122/123 are RIT/XIT/SPLIT, whose "enabled" was the dialog's way of saying
  the rig has that feature ON -- see the header.  102/104 are the VFO frequency
  rows, and there the meaning really is enabled/disabled: the INACTIVE VFO is
  greyed, which a TPanel does natively. }
function PanelEnableToForm(const aPanel: integer; const aControlId: integer;
                           const aEnabled: boolean): boolean;
var
   f: TfrmRadioPanel;
begin
   Result := False;
   f := FormForSlot(aPanel);
   if f = nil then
      begin
      Exit;
      end;

   case aControlId of
     121:
        begin
        f.SetFlag(0, aEnabled);
        f.ApplyInk;
        end;
     122:
        begin
        f.SetFlag(1, aEnabled);
        f.ApplyInk;
        end;
     123:
        begin
        f.SetFlag(2, aEnabled);
        f.ApplyInk;
        end;
     102: f.lblVFOA.Enabled := aEnabled;
     104: f.lblVFOB.Enabled := aEnabled;
   else
     Exit;
   end;

   (* The VFO rows' Enabled is the rig's A/B state; their weight follows it. *)
   if (aControlId = 102) or (aControlId = 104) then
      begin
      f.SyncVFOWeights;
      end;

   Result := True;
end;

{ ---------------------------------------------------------- construction --- }

function RadioPanelForm(const aID: WindowsType): TfrmRadioPanel;
begin
   Result := GForms[SlotOf(aID)];
end;

procedure TfrmRadioPanel.CaptureDesign;
begin
   CaptureDesignLayout(Self, FDesign, FDesignW, FDesignH);

   (* THE SPECTRUM BUTTON FOLLOWS THE LINK (2026-11-23). It is shown only while
     the radio is connected, and nothing tells the panel the moment a radio
     powers on or drops -- RadioPanelsRefreshActive runs on a profile change or
     an active-radio switch, not on a connection. A one-second tick while the
     panel is open is cheap (a few field reads) and needs no new event from the
     radio threads. Owned by the form, so it is freed with it. *)
   FSpectrumTimer := TTimer.Create(Self);
   FSpectrumTimer.Interval := 1000;
   FSpectrumTimer.OnTimer  := SpectrumTimerTick;
   FSpectrumTimer.Enabled  := True;
   (* After the capture: a control that is given a color of its own must not
     change what was designed. *)
   WatchDrawingDark(Self, DrawnColorsChanged);
end;

procedure TfrmRadioPanel.SpectrumTimerTick(Sender: TObject);
begin
   if Visible then
      begin
      UpdateSpectrumButton;
      (* What nothing announces: a TX by CAT for WSJT-X or a TCI client. *)
      SyncTransmit;
      end;
end;

{ SCALED LIVE, NOT ON A DEBOUNCE TIMER.

  This first copied the DX cluster's 80 ms debounce, and it was the wrong
  borrowing.  The console debounces because rescaling it repaints every line of
  an 80-column list; repositioning twelve panels is a handful of SetBounds calls
  and costs nothing.  What the timer bought was a visible delay: during the drag
  the panels stayed at the OLD size and then snapped when the mouse settled,
  which NY4I could watch happen (2026-08-31).  Tracking the drag directly has no
  stale state to see.

  The form is DoubleBuffered (.lfm) so twelve controls moving at once do not
  flicker while they do it.

  THE OPERATOR DECIDES HOW BIG THE DATA IS: drag the panel larger and the VFO
  readout grows with it, rather than sitting at its designed size in the corner
  of an empty window.  The floor is 100%, which pairs with
  ApplyContentMinimumSize refusing to shrink the window past its content. }
procedure TfrmRadioPanel.HandleResize(Sender: TObject);
begin
   if Length(FDesign) = 0 then
      begin
      Exit;      { before CaptureDesign -- nothing to scale from yet }
      end;

   { No ceiling: 400% stopped the readout part-way across a wide window and
     left the rest empty.  The operator sizing the window IS the decision. }
   ApplyLayoutScale(Self, FDesign, FDesignW, FDesignH, 100);
end;

procedure CreateTR4WRadioPanelWindow(const aID: WindowsType);
var
   slot: integer;
begin
   slot := SlotOf(aID);
   if GForms[slot] = nil then
      begin
      GForms[slot] := TfrmRadioPanel.Create(nil);
      GForms[slot].Slot := slot;

      { HERE, and only here: the form is at its designed size for exactly this
        moment.  A saved window position is restored afterwards, and capturing
        after that would record a resized layout as the design. }

      GForms[slot].CaptureDesign;
      end;

   // A TOOL WINDOW HAS NO OWNER FORM (issue #1).  See LeaveFormUnowned.
   LeaveFormUnowned(GForms[slot]);

   { THE PANEL MAY NOT BE SHRUNK PAST ITS OWN READOUT.  It had no Constraints at
     all, so the window could be dragged down until the VFO frequencies were
     clipped -- with nothing to say so, which is the same complaint the open-
     contest dialog had about its category rows (NY4I, 2026-08-31).

     Derived from the controls rather than typed into the .lfm; see
     ApplyContentMinimumSize.  The owner decision above does not change the
     frame, so the order of the two calls does not matter. }

   ApplyContentMinimumSize(GForms[slot]);

   GForms[slot].SyncActiveTint;
   GForms[slot].SyncVFOWeights;
   GForms[slot].UpdateSpectrumButton;

   (* AFTER the form exists and is owned, and on EVERY open rather than only on
     creation: the form object is kept and re-shown (see MainUnit's
     CloseTR4WWindow -- Hide, not DestroyWindow), and ForgetPanel clears this
     label's cache entry on the way out, so a re-show has exactly the same gap a
     first open does. *)
   SyncPanelStatusFromCondition(slot);
end;

initialization
   PanelTextHook   := @PanelTextToForm;
   PanelEnableHook := @PanelEnableToForm;
   PanelOpenHook   := @PanelSlotIsOpen;

end.
