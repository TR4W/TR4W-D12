unit uWinKeyerCheck;
{$I tr4w.inc}

(* DOES A WINKEYER ANSWER ON THIS PORT? The keyer editor's Test button (issue 564).

  It opens the port, asks for the echo and the version as uWinKey does when it opens the
  keyer to use it, and closes it again. No setting is read or changed, in TR4W or in
  the keyer. A keyer that TR4W has open is not opened a second time: what is known of
  it is the answer.

  CheckWinKeyer waits, about three seconds at the most for a port that opens and is
  silent, and as long as the system takes for one that does not open: so it runs on a
  thread of its own (TWinKeyerCheckThread), which tells the window when it is done. *)

interface

uses
   Classes;

(* aAnswered and what to tell the operator. *)
function CheckWinKeyer(const aPortName: string;
                       const aArgs: array of string;
                       out aText: string): boolean;

type
   TWinKeyerCheckThread = class(TThread)
   private
      FPortName: string;
      FAnswered: boolean;
      FText: string;
   protected
      procedure Execute; override;
   public
      (* aDone is called on the main thread; the thread frees itself after it. Set
        OnTerminate to nil to hear nothing. *)
      constructor Create(const aPortName: string; const aDone: TNotifyEvent);
      property PortName: string read FPortName;
      property Answered: boolean read FAnswered;
      property Text: string read FText;
   end;

implementation

uses
   SysUtils,
   uAppStrings,
   uCrashLog,        (* LogCaughtException *)
   uKeyerState,
   uPortAddress,     (* SameDeviceName *)
   uSerialPort,
   uStartupArgs,     (* CommandLineStartupArgs *)
   uWinKey,
   uWinKeyerPorts;

function CheckWinKeyer(const aPortName: string;
                       const aArgs: array of string;
                       out aText: string): boolean;
var
   port: TSerialPort;
   reason: string;
   echo, version: Byte;
   family, known: integer;
begin
   Result := False;
   if not wkBeginTest(aPortName) then
      begin
      Result := wkActive and wkPortInUse(aPortName);
      if Result then
         begin
         KeyerState.GetIdentity(family, known);
         aText := UnicodeFormat(SKeyerTestInUse, [family, known, ShownDeviceName(aPortName)]);
         end
      else
         begin
         aText := UnicodeFormat(SKeyerTestOpening, [ShownDeviceName(aPortName)]);
         end;
      Exit;
      end;

   port := nil;
   try
      port := NewWinKeyerPort(aPortName, aArgs, reason);
      if port = nil then
         begin
         aText := UnicodeFormat(SKeyerTestNotOpened, [ShownDeviceName(aPortName), reason]);
         Exit;
         end;
      try
         wkOpenSerial(port);
         try
            wkAskEcho(port);
            if not wkReadAnswer(port, echo) then
               begin
               aText := UnicodeFormat(SKeyerTestSilent, [ShownDeviceName(aPortName)]);
               end
            else if echo <> wkECHOTESTBYTE then
               begin
               aText := UnicodeFormat(SKeyerTestNoWinKeyer, [ShownDeviceName(aPortName)]);
               end
            else
               begin
               port.WriteBytes([wkHOSTOPEN[0], wkHOSTOPEN[1]]);
               if wkReadAnswer(port, version) then
                  begin
                  Result := True;
                  aText := UnicodeFormat(SKeyerTestAnswered,
                                         [wkFamilyOf(version), version, ShownDeviceName(aPortName)]);
                  if wkFamilyOf(version) >= 3 then
                     begin
                     wkReadOwnSettings(port);      (* the window shows them *)
                     end;
                  end
               else
                  begin
                  aText := UnicodeFormat(SKeyerTestSilent, [ShownDeviceName(aPortName)]);
                  end;
               port.WriteBytes([wkHOSTCLOSE[0], wkHOSTCLOSE[1]]);
               end;
         finally
            port.Close;
         end;
      except
         on E: Exception do
            begin
            Result := False;
            aText := UnicodeFormat(SKeyerTestNotOpened, [ShownDeviceName(aPortName), string(E.Message)]);
            end;
      end;
   finally
      port.Free;
      wkEndTest;      (* last: TR4W may open the port from here on *)
   end;
end;

constructor TWinKeyerCheckThread.Create(const aPortName: string; const aDone: TNotifyEvent);
begin
   inherited Create(True);
   FreeOnTerminate := True;
   FPortName := aPortName;
   OnTerminate := aDone;
end;

procedure TWinKeyerCheckThread.Execute;
begin
   try
      FAnswered := CheckWinKeyer(FPortName, CommandLineStartupArgs, FText);
   except
      on E: Exception do
         begin
         LogCaughtException('the WinKeyer test', E);
         FText := UnicodeFormat(SKeyerTestNotOpened, [ShownDeviceName(FPortName), string(E.Message)]);
         end;
   end;
end;

end.
