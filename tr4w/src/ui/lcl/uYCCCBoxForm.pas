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
   Classes, LCLType, Forms, Controls, StdCtrls, ExtCtrls, Buttons,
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
      lblSwitch: TLabel;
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
   SysUtils, Graphics,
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

(* Empty when both are on AUTO. *)
function SwitchesText(const aStatus: TYCCCStatus): string;
begin
   Result := '';
   if aStatus.TxSwitch <> 0 then
      begin
      Result := UnicodeFormat(SYCCCWinTxSwitch, [aStatus.TxSwitch]);
      end;
   if aStatus.RxSwitch <> 0 then
      begin
      if Result <> '' then
         begin
         Result := Result + LineEnding;
         end;
      Result := Result + UnicodeFormat(SYCCCWinRxSwitch, [aStatus.RxSwitch]);
      end;
end;

destructor TfrmYCCCBox.Destroy;
begin
   FreeAndNil(FStatus);
   inherited Destroy;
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
   Light(shpRx1, connected and (aStatus.Stereo or (aStatus.RxRadio = 1)), clLime);
   Light(shpRx2, connected and (aStatus.Stereo or (aStatus.RxRadio = 2)), clLime);
   btnBoth.Enabled := connected;

   lblSwitch.Visible := connected;
   lblSwitch.Caption := UTF8Encode(SwitchesText(aStatus));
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
