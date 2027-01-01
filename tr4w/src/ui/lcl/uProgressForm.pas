unit uProgressForm;

(* HOW FAR A LONG JOB HAS COME: a title, what it is doing, and a bar.

   FOR WORK THAT RUNS ON THE MAIN THREAD and cannot be handed to another (the
   ADIF import, which parses and scores through the session's own globals).
   NO MESSAGE IS PROCESSED WHILE IT SHOWS, on purpose: a timer, a network QSO or
   a key answered half way through such a job would run over those same globals.
   So the window paints itself (Update), and the keyboard and mouse wait.

   Hide it before any question or message box. *)

{$I ..\..\tr4w.inc}

interface

uses
   Classes, Forms, Controls, StdCtrls, ComCtrls;

type
   TfrmProgress = class(TForm)
      lblWhat: TLabel;
      pbDone: TProgressBar;
   end;

(* aTotal 0: no count to show, the bar stays as it is. *)
procedure ShowProgress(const aTitle, aWhat: string; aTotal: integer = 0);
(* aWhat may hold %d twice, for aDone and the total. *)
procedure StepProgress(const aWhat: string; aDone: integer);
procedure HideProgress;

implementation

{$R *.lfm}

uses
   SysUtils,
   LCLType,
   LCLIntf,       (* PeekMessage -- see KeepAlive *)
   utils_text;    (* LclText *)

var
   GProgress: TfrmProgress = nil;

(* WINDOWS CALLS A PROGRAM THAT HAS NOT LOOKED AT ITS QUEUE FOR FIVE SECONDS "NOT
   RESPONDING" and paints over its windows, this one included. Looking is
   enough: PM_NOREMOVE takes nothing out, so nothing queued is answered here.
   The LCL has no property for this. *)
procedure KeepAlive;
var
   seen: TMsg;
begin
   PeekMessage(seen, 0, 0, 0, PM_NOREMOVE);
end;

(* THE BAR AT aDone AT ONCE. Windows slides a bar forward over about a second,
   so it lagged behind the count beside it, but moves one back immediately:
   hence one past the place, and back. *)
procedure SetBar(aDone: integer);
var
   bar: TProgressBar;
   total: integer;
begin
   bar := GProgress.pbDone;
   total := bar.Max;
   bar.Max := total + 1;
   bar.Position := aDone + 1;
   bar.Position := aDone;
   bar.Max := total;
end;

procedure ShowProgress(const aTitle, aWhat: string; aTotal: integer);
begin
   if GProgress = nil then
      begin
      GProgress := TfrmProgress.Create(Application);
      end;
   Screen.Cursor := crHourGlass;
   GProgress.Caption := LclText(aTitle);
   if aTotal > 0 then
      begin
      GProgress.pbDone.Position := 0;
      GProgress.pbDone.Max := aTotal;
      end;
   GProgress.lblWhat.Caption := LclText(aWhat);
   GProgress.Show;
   GProgress.Update;
   KeepAlive;
end;

procedure StepProgress(const aWhat: string; aDone: integer);
begin
   if (GProgress = nil) or (not GProgress.Visible) then
      begin
      Exit;
      end;
   SetBar(aDone);
   GProgress.lblWhat.Caption := LclText(UnicodeFormat(aWhat, [aDone, GProgress.pbDone.Max]));
   GProgress.Update;
   KeepAlive;
end;

procedure HideProgress;
begin
   if (GProgress = nil) or (not GProgress.Visible) then
      begin
      Exit;
      end;
   GProgress.Hide;
   Screen.Cursor := crDefault;
end;

end.
