unit uRadioPanelState;

(* WHAT A RADIO PANEL SAYS ABOUT WHICH RADIO, AND WHICH VFO -- the UI refresh
  proposal's "Radio display" (docs/TR4W_UI_REFRESH_PROPOSAL.md), 2026-11-22.

  Two separate facts, kept apart on purpose:

    THE ACTIVE RADIO is the station's choice (ActiveRadioPtr; SO2R swaps it).
    It is shown by the panel's cyan tint, unchanged, and by a compact "Active"
    label on the active radio's panel only. RadioPanelShowsActive decides it.

    THE ACTIVE VFO is the RIG's state (VFO A or B, from the polling thread). It
    is shown by the readouts' weight: the VFO the rig names keeps the bold the
    form was designed with, and the other one drops to regular (it was already
    greyed). VFOReadoutIsBold decides it.

  WEIGHT, NOT SIZE. The panel's scaler (uLCLFormHelpers.ApplyLayoutScale)
  rewrites every control's Font.Height on each resize and never touches the
  style, so a style survives a drag where a larger size step would not; and a
  regular face is narrower than the bold one the readout was designed to hold,
  so the change can only make text fit better, never worse.

  THE TRANSMIT BOX (issue 549) is a third: whether THIS radio transmits, active
  or not. RadioPanelTransmit decides it.

  NO LCL. uRadioPanelForm asks the controls (Enabled) and the radio pointers
  and hands the answers in; uTestRadioPanelState pins every rule. *)

{$I tr4w.inc}

interface

type
   TRadioPanelTransmit = (
      rptNone,             (* receiving: TX, in the window's color *)
      rptTransmitting,     (* TX, white on red *)
      rptInhibited,        (* INH, in the window's color: it would not radiate *)
      rptInhibitedKeyed    (* INH, in the alert color: keyed, and no RF *)
      );

(* What a radio's transmit box shows. aInhibited: the radio reports that it will
  not radiate. aInhibitAlert: TR4W keyed it all the same and its alert is up,
  which can be before the radio reports TX. *)
function RadioPanelTransmit(const aTransmitting, aInhibited,
                            aInhibitAlert: boolean): TRadioPanelTransmit;

(* Whether that box says that the radio is keyed, whether or not it radiates. *)
function PanelTransmitIsKeyed(const aShown: TRadioPanelTransmit): boolean;

(* THE MAIN WINDOW'S BOX (issue 549): the radio that is keyed, active or not, or 0.
  Both keyed: the active one. *)
function KeyedRadioShown(const aActiveSlot: integer;
                         const aKeyed1, aKeyed2: boolean): integer;

(* Whether the panel for aPanelSlot (1 or 2) is the active radio's, given
  aActiveSlot (1 or 2, or 0 when neither radio is active). A slot outside 1..2
  is never the active one. *)
function RadioPanelShowsActive(const aPanelSlot, aActiveSlot: integer): boolean;

(* Whether a VFO readout is drawn bold. aThisVFOActive / aOtherVFOActive are
  whether the rig names this readout's VFO and the other one (the panel's
  Enabled state). A readout drops to regular ONLY when the rig names the OTHER
  VFO alone; when the rig names neither or both (vfoUnknown), both stay bold,
  which is the panel as designed. *)
function VFOReadoutIsBold(const aThisVFOActive, aOtherVFOActive: boolean): boolean;

implementation

function RadioPanelTransmit(const aTransmitting, aInhibited,
                            aInhibitAlert: boolean): TRadioPanelTransmit;
begin
   if aInhibitAlert or (aInhibited and aTransmitting) then
      begin
      Result := rptInhibitedKeyed;
      end
   else if aInhibited then
      begin
      Result := rptInhibited;
      end
   else if aTransmitting then
      begin
      Result := rptTransmitting;
      end
   else
      begin
      Result := rptNone;
      end;
end;

function PanelTransmitIsKeyed(const aShown: TRadioPanelTransmit): boolean;
begin
   Result := aShown in [rptTransmitting, rptInhibitedKeyed];
end;

function KeyedRadioShown(const aActiveSlot: integer;
                         const aKeyed1, aKeyed2: boolean): integer;
begin
   Result := 0;
   if aKeyed1 and (not aKeyed2) then
      begin
      Result := 1;
      end
   else if aKeyed2 and (not aKeyed1) then
      begin
      Result := 2;
      end
   else if aKeyed1 and aKeyed2 then
      begin
      Result := aActiveSlot;
      end;
end;

function RadioPanelShowsActive(const aPanelSlot, aActiveSlot: integer): boolean;
begin
   Result := (aPanelSlot >= 1)          and
             (aPanelSlot <= 2)          and
             (aPanelSlot = aActiveSlot);
end;

function VFOReadoutIsBold(const aThisVFOActive, aOtherVFOActive: boolean): boolean;
begin
   Result := aThisVFOActive or (not aOtherVFOActive);
end;

end.
