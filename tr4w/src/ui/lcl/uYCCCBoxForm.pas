unit uYCCCBoxForm;

(* THE YCCC SO2R BOX WINDOW (NY4I, 2026-12-28: "an indication of connected or not and a
   simple controller is sufficient"). A tool window on the Windows menu.

   TWO PAIRS OF ARROWS, red for transmit and green for receive. The left one is radio 1,
   the right one radio 2; both green ones are lit when both radios are heard. They show
   what the box DOES: a switch on its front that is not on AUTO overrides TR4W, and the
   bottom line says so.

   A CLICK ON A RED ARROW SWAPS THE RADIOS, as Alt-R does: the box alone transmitting on
   the other radio would log on the wrong one. A click on a green one is OTRSP=RX1 or RX2. *)

{$I ..\..\tr4w.inc}

interface

uses
   Classes, LCLType, Forms, Controls, StdCtrls, ExtCtrls, Buttons, Graphics,
   uYCCCSO2R;       (* TYCCCStatus *)

type
   TfrmYCCCBox = class(TForm)
      shpLink: TShape;
      lblLink: TLabel;
      lblTx: TLabel;
      lblTx1: TLabel;
      shpTx1: TShape;
      shpTx2: TShape;
      lblTx2: TLabel;
      lblRx: TLabel;
      lblRx1: TLabel;
      shpRx1: TShape;
      shpRx2: TShape;
      lblRx2: TLabel;
      btnBoth: TSpeedButton;
      lblHeadphones: TLabel;
      lblTxRadio: TLabel;
      lblInhibit: TLabel;
      lblRxRadio: TLabel;
      tmrRefresh: TTimer;
      procedure HandleCreate(Sender: TObject);
      procedure HandleShow(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure RefreshTick(Sender: TObject);
      procedure TxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
                          X, Y: integer);
      procedure RxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
                          X, Y: integer);
      procedure BothClick(Sender: TObject);
   private
      FStatus: TYCCCStatus;
      FStripes: Graphics.TBitmap;
      procedure ShowStripes;
      procedure Listen(const aRadio2, aBoth: boolean);
   public
      destructor Destroy; override;
      procedure ShowStatus(const aStatus: TYCCCStatus);
   end;

var
   TR4WYCCCBoxForm: TfrmYCCCBox = nil;

procedure CreateTR4WYCCCBoxWindow;

implementation

{$R *.lfm}

uses
   VC,                 (* tw_YCCCBOXWINDOW_INDEX *)
   MainUnit,           (* CloseTR4WWindow, FrmSetFocus *)
   LOGK1EA,            (* ActiveRadio *)
   LOGSUBS1,           (* SwapRadios *)
   LogWind,            (* QuickDisplayError *)
   SysUtils,
   uAppStrings,
   uLCLFormHelpers;    (* LeaveFormUnowned *)

procedure Light(const aLamp: TShape; const aOn: boolean; const aColor: TColor);
begin
   if aOn then
      begin
      aLamp.Brush.Color := aColor;
      end
   else
      begin
      aLamp.Brush.Color := clBtnFace;
      end;
end;

function LinkText(const aLink: TYCCCLink): string;
begin
   case aLink of
      ylConnected:
         begin
         Result := SYCCCWinConnected;
         end;
      ylNotFound:
         begin
         Result := SYCCCWinNotFound;
         end;
      ylInUse:
         begin
         Result := SYCCCWinInUse;
         end;
      ylFailed:
         begin
         Result := SYCCCWinFailed;
         end;
   else
      begin
      Result := SYCCCWinOff;
      end;
   end;
end;

function HeadphonesText(const aStatus: TYCCCStatus): string;
var
   mode: string;
begin
   case aStatus.Headphones of
      yhSymmetric:
         begin
         mode := SYCCCHeadphonesSymmetric;
         end;
      yhSpatial:
         begin
         mode := SYCCCHeadphonesSpatial;
         end;
   else
      begin
      mode := SYCCCHeadphonesNormal;
      end;
   end;
   if (not aStatus.Blend) or (aStatus.Headphones = yhSymmetric) then
      begin
      Result := UnicodeFormat(SYCCCWinHeadphones, [mode]);
      end
   else if aStatus.Stereo then
      begin
      Result := UnicodeFormat(SYCCCWinHeadphonesBlend, [mode, aStatus.BlendAmount]);
      end
   else
      begin
      Result := UnicodeFormat(SYCCCWinHeadphonesWaiting, [mode, aStatus.BlendAmount]);
      end;
end;

(* Latch and Split Stereo, those that are on; empty when neither is. Symmetric has no
  stereo to split. *)
function HeadphoneRulesText(const aStatus: TYCCCStatus): string;
begin
   Result := '';
   if aStatus.Latch then
      begin
      Result := SYCCCLatch;
      end;
   if aStatus.SplitStereo and (aStatus.Headphones <> yhSymmetric) then
      begin
      if Result <> '' then
         begin
         Result := Result + ', ';
         end;
      Result := Result + SYCCCSplitStereo;
      end;
   if Result <> '' then
      begin
      Result := LineEnding + UnicodeFormat(SYCCCWinHeadphoneRules, [Result]);
      end;
end;

(* With an asterisk while the switch on the front of the box decides. *)
function RadioText(const aText: string; const aRadio, aSwitch: integer): string;
begin
   Result := UnicodeFormat(aText, [aRadio]);
   if aSwitch <> 0 then
      begin
      Result := Result + ' ' + SYCCCWinBySwitch;
      end;
end;

function ReceiveText(const aStatus: TYCCCStatus): string;
begin
   if aStatus.Stereo then
      begin
      Result := SYCCCWinRxBoth;
      end
   else
      begin
      Result := RadioText(SYCCCWinRxRadio, aStatus.RxRadio, aStatus.RxSwitch);
      end;
end;

destructor TfrmYCCCBox.Destroy;
begin
   if FStripes <> nil then
      begin
      shpRx1.Brush.Bitmap := nil;
      shpRx2.Brush.Bitmap := nil;
      FreeAndNil(FStripes);
      end;
   FreeAndNil(FStatus);
   inherited Destroy;
end;

(* STRIPED GREEN IS BLEND AT WORK: some of each radio in both ears (NY4I, 2026-12-29).
  A pattern of its own: the hatch of a brush is one pixel wide and hardly seen.

  A COLOR TAKES THE PATTERN OFF, so an arrow gets one or the other, never both: the
  stripes were gone at the second refresh. *)
procedure TfrmYCCCBox.ShowStripes;
const
   SIZE = 8;
var
   x, y: integer;
begin
   if FStripes = nil then
      begin
      FStripes := Graphics.TBitmap.Create;
      FStripes.SetSize(SIZE, SIZE);
      for y := 0 to SIZE - 1 do
         begin
         for x := 0 to SIZE - 1 do
            begin
            if (x + y) mod SIZE < SIZE div 2 then
               begin
               FStripes.Canvas.Pixels[x, y] := clLime;
               end
            else
               begin
               FStripes.Canvas.Pixels[x, y] := clBtnFace;
               end;
            end;
         end;
      end;
   shpRx1.Brush.Bitmap := FStripes;
   shpRx2.Brush.Bitmap := FStripes;
end;

procedure TfrmYCCCBox.HandleCreate(Sender: TObject);
begin
   FStatus := TYCCCStatus.Create;
   Caption := UTF8Encode(SPrefsYCCCBoxHeading);
   (* As printed on the box, in every language. *)
   lblTx.Caption := 'TX';
   lblRx.Caption := 'RX';
   btnBoth.Caption := UTF8Encode(SYCCCWinBoth);
   btnBoth.Hint := UTF8Encode(SYCCCWinBothHint);
   lblInhibit.Caption := UTF8Encode(SYCCCWinInhibit);
   lblInhibit.Hint := UTF8Encode(SYCCCWinInhibitHint);
   shpTx1.Hint := UTF8Encode(UnicodeFormat(SYCCCWinTxHint, [1]));
   shpTx2.Hint := UTF8Encode(UnicodeFormat(SYCCCWinTxHint, [2]));
   shpRx1.Hint := UTF8Encode(UnicodeFormat(SYCCCWinRxHint, [1]));
   shpRx2.Hint := UTF8Encode(UnicodeFormat(SYCCCWinRxHint, [2]));
end;

procedure TfrmYCCCBox.HandleShow(Sender: TObject);
begin
   RefreshTick(Sender);
   tmrRefresh.Enabled := True;
end;

procedure TfrmYCCCBox.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   (* HIDE, NOT FREE, as every tool window: CloseTR4WWindow owns the lifetime. *)
   CloseAction := caHide;
   tmrRefresh.Enabled := False;
   CloseTR4WWindow(tw_YCCCBOXWINDOW_INDEX);
end;

procedure TfrmYCCCBox.HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      Close;
      end;
end;

procedure TfrmYCCCBox.RefreshTick(Sender: TObject);
begin
   YCCCReadStatus(FStatus);
   ShowStatus(FStatus);
end;

(* A control given what it already shows does not repaint, so this may run often. *)
procedure TfrmYCCCBox.ShowStatus(const aStatus: TYCCCStatus);
var
   connected: boolean;
begin
   connected := aStatus.Link = ylConnected;
   Light(shpLink, connected, clLime);
   lblLink.Caption := UTF8Encode(LinkText(aStatus.Link));

   Light(shpTx1, connected and (aStatus.TxRadio = 1), clRed);
   Light(shpTx2, connected and (aStatus.TxRadio = 2), clRed);
   if connected and aStatus.HeadphonesKnown and aStatus.Blend and aStatus.Stereo then
      begin
      ShowStripes;
      end
   else
      begin
      Light(shpRx1, connected and (aStatus.Stereo or (aStatus.RxRadio = 1)), clLime);
      Light(shpRx2, connected and (aStatus.Stereo or (aStatus.RxRadio = 2)), clLime);
      end;
   lblHeadphones.Visible := aStatus.HeadphonesKnown;
   lblHeadphones.Caption := UTF8Encode(HeadphonesText(aStatus) + HeadphoneRulesText(aStatus));
   btnBoth.Enabled := connected and (aStatus.Headphones <> yhSymmetric);

   lblTxRadio.Visible := connected;
   lblTxRadio.Caption := UTF8Encode(RadioText(SYCCCWinTxRadio, aStatus.TxRadio, aStatus.TxSwitch));
   lblInhibit.Visible := connected and aStatus.Inhibited;
   lblRxRadio.Visible := connected;
   lblRxRadio.Caption := UTF8Encode(ReceiveText(aStatus));
end;

(* The Tag of an arrow is its radio. *)
procedure TfrmYCCCBox.TxMouseUp(Sender: TObject; Button: TMouseButton;
   Shift: TShiftState; X, Y: integer);
begin
   if (Button = mbLeft) and (TComponent(Sender).Tag <> Integer(ActiveRadio)) then
      begin
      SwapRadios;
      end;
   FrmSetFocus;
end;

procedure TfrmYCCCBox.Listen(const aRadio2, aBoth: boolean);
begin
   if ycccActive then
      begin
      YCCCSetRxMode(aRadio2, aBoth);
      end
   else if YCCCSwitchingWanted then
      begin
      QuickDisplayError(SYCCCNotSentNoBox);
      end
   else
      begin
      (* The keyer may have the box open, and the window then says Connected. *)
      QuickDisplayError(SPrefsYCCCBoxHeading + ': ' + SYCCCWinOff);
      end;
   FrmSetFocus;
end;

procedure TfrmYCCCBox.RxMouseUp(Sender: TObject; Button: TMouseButton;
   Shift: TShiftState; X, Y: integer);
begin
   if Button = mbLeft then
      begin
      Listen(TComponent(Sender).Tag = 2, False);
      end;
end;

procedure TfrmYCCCBox.BothClick(Sender: TObject);
begin
   Listen(False, True);
end;

procedure CreateTR4WYCCCBoxWindow;
begin
   if TR4WYCCCBoxForm = nil then
      begin
      TR4WYCCCBoxForm := TfrmYCCCBox.Create(Application);
      end;
   LeaveFormUnowned(TR4WYCCCBoxForm);
end;

end.
