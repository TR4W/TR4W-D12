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
unit uRT21FindDialog;
{$I ..\..\tr4w.inc}

interface

uses
   Classes, ExtCtrls, StdCtrls, uRT21Discovery;

type
   TRT21FoundEvent = procedure(const aHost: string; aPort: integer) of object;

   IRT21FindTicket = interface(IRT21ScanCancellation)
      procedure Cancel;
      function ReadResult(out aFound: TRT21Found; out aFailed: boolean): boolean;
   end;

   TRT21FindButton = class(TComponent)
   private
      FHostEdit: TEdit;
      FPortEdit: TEdit;
      FButton: TButton;
      FTimer: TTimer;
      FTicket: IRT21FindTicket;
      FOnFound: TRT21FoundEvent;
      procedure ButtonClick(Sender: TObject);
      procedure PollFind(Sender: TObject);
      procedure EndSearch;
   public
      constructor Create(aOwner: TComponent; aHostEdit, aPortEdit: TEdit;
                         aButton: TButton; aOnFound: TRT21FoundEvent); reintroduce;
      destructor Destroy; override;
      procedure Cancel;
   end;

// A blank or invalid TCP port returns zero. Discovery can scan without a port.
function ReadRotatorTcpPort(const aText: string): integer;

implementation

uses
   SysUtils, SyncObjs, Dialogs, Controls, Forms, Log4D, uAppStrings, utils_text;

type
   TRT21FindTicket = class(TInterfacedObject, IRT21ScanCancellation, IRT21FindTicket)
   private
      FLock: TCriticalSection;
      FCancelled: boolean;
      FFinished: boolean;
      FFailed: boolean;
      FFound: TRT21Found;
   public
      constructor Create;
      destructor Destroy; override;
      procedure Cancel;
      function IsCancelled: boolean;
      procedure Complete(const aFound: TRT21Found; aFailed: boolean);
      function ReadResult(out aFound: TRT21Found; out aFailed: boolean): boolean;
   end;

   TRT21FindThread = class(TThread)
   private
      FTicket: IRT21ScanCancellation;
      FResultTarget: TRT21FindTicket;
      FHost: string;
      FPort: integer;
   protected
      procedure Execute; override;
   public
      constructor Create(const aHost: string; aPort: integer; aTicket: TRT21FindTicket);
   end;

function ReadRotatorTcpPort(const aText: string): integer;
var
   port: Longint;
   code: integer;
begin
   ValChecked(Trim(aText), port, code);
   Result := 0;
   if (code = 0) and (port >= 1) and (port <= 65535) then
      begin
      Result := port;
      end;
end;

constructor TRT21FindTicket.Create;
begin
   inherited Create;
   FLock := TCriticalSection.Create;
end;

destructor TRT21FindTicket.Destroy;
begin
   FLock.Free;
   inherited Destroy;
end;

procedure TRT21FindTicket.Cancel;
begin
   FLock.Enter;
   try
      FCancelled := True;
   finally
      FLock.Leave;
   end;
end;

function TRT21FindTicket.IsCancelled: boolean;
begin
   FLock.Enter;
   try
      Result := FCancelled;
   finally
      FLock.Leave;
   end;
end;

procedure TRT21FindTicket.Complete(const aFound: TRT21Found; aFailed: boolean);
begin
   FLock.Enter;
   try
      FFound := aFound;
      FFailed := aFailed;
      FFinished := True;
   finally
      FLock.Leave;
   end;
end;

function TRT21FindTicket.ReadResult(out aFound: TRT21Found; out aFailed: boolean): boolean;
begin
   FLock.Enter;
   try
      Result := FFinished;
      aFound := FFound;
      aFailed := FFailed;
   finally
      FLock.Leave;
   end;
end;

constructor TRT21FindThread.Create(const aHost: string; aPort: integer;
                                  aTicket: TRT21FindTicket);
begin
   inherited Create(True);
   FreeOnTerminate := True;
   FHost := aHost;
   FPort := aPort;
   FTicket := aTicket;
   FResultTarget := aTicket;
end;

procedure TRT21FindThread.Execute;
var
   found: TRT21Found;
begin
   try
      found := FindRT21(FHost, FPort, FTicket);
      FResultTarget.Complete(found, False);
   except
      on E: Exception do
         begin
         TLogLogger.GetLogger('TR4WDebugLog').Warn('[RT-21] Find failed: %s', [E.Message]);
         FResultTarget.Complete(Default(TRT21Found), True);
         end;
   end;
end;

constructor TRT21FindButton.Create(aOwner: TComponent; aHostEdit, aPortEdit: TEdit;
                                   aButton: TButton; aOnFound: TRT21FoundEvent);
begin
   inherited Create(aOwner);
   FHostEdit := aHostEdit;
   FPortEdit := aPortEdit;
   FButton := aButton;
   FOnFound := aOnFound;
   FButton.OnClick := ButtonClick;
   FTimer := TTimer.Create(Self);
   FTimer.Enabled := False;
   FTimer.Interval := 100;
   FTimer.OnTimer := PollFind;
   FButton.Caption := SRotatorFind;
end;

destructor TRT21FindButton.Destroy;
begin
   Cancel;
   FButton.OnClick := nil;
   inherited Destroy;
end;

procedure TRT21FindButton.Cancel;
begin
   if FTicket = nil then
      begin
      Exit;
      end;
   FTicket.Cancel;
   FTicket := nil;
   EndSearch;
   FButton.Caption := SRotatorFind;
   FButton.Hint := '';
end;

procedure TRT21FindButton.EndSearch;
begin
   if FTimer.Enabled then
      begin
      FTimer.Enabled := False;
      Screen.EndWaitCursor;
      end;
end;

procedure TRT21FindButton.ButtonClick(Sender: TObject);
var
   ticket: TRT21FindTicket;
   worker: TRT21FindThread;
   port: integer;
begin
   if FTicket <> nil then
      begin
      Cancel;
      Exit;
      end;

   port := ReadRotatorTcpPort(FPortEdit.Text);
   if (port = 0) and (Trim(FPortEdit.Text) <> '') then
      begin
      FPortEdit.SetFocus;
      ShowMessage(SRotatorTCPPortBad);
      Exit;
      end;

   ticket := TRT21FindTicket.Create;
   FTicket := ticket;
   try
      worker := TRT21FindThread.Create(UTF8Decode(Trim(FHostEdit.Text)), port, ticket);
      worker.Start;
   except
      Cancel;
      ShowMessage(SRotatorFindFailed);
      Exit;
   end;
   FButton.Caption := SWizCancel;
   FButton.Hint := SRotatorFindSearching;
   Screen.BeginWaitCursor;
   FTimer.Enabled := True;
end;

procedure TRT21FindButton.PollFind(Sender: TObject);
var
   ticket: IRT21FindTicket;
   found: TRT21Found;
   deviceName: string;
   failed: boolean;
   answer: integer;
begin
   ticket := FTicket;
   if (ticket = nil) or (not ticket.ReadResult(found, failed)) then
      begin
      Exit;
      end;
   EndSearch;

   if failed or (found.Host = '') then
      begin
      Cancel;
      if failed then
         begin
         ShowMessage(SRotatorFindFailed);
         end
      else
         begin
         ShowMessage(SRotatorFindNone);
         end;
      Exit;
      end;

   // Keep the ticket during the confirmation. Closing the owner or changing
   // drafts cancels it and suppresses a callback into obsolete controls.
   deviceName := found.Firmware;
   if deviceName = '' then
      begin
      deviceName := 'RT-21';
      end;
   answer := QuestionDlg(SRotatorFind,
      Format(SRotatorFindUse, [LclText(found.Host), found.Port, LclText(deviceName)]),
      mtConfirmation, [mrYes, mrCancel, 'IsDefault', 'IsCancel'], 0);
   if ticket.IsCancelled then
      begin
      Exit;
      end;
   Cancel;
   if (answer = mrYes) and Assigned(FOnFound) then
      begin
      FOnFound(found.Host, found.Port);
      end;
end;

end.
