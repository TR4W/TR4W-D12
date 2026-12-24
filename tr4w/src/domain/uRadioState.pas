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

{ WHAT THE RADIO IS DOING, as state rather than as a widget write.

  The second concrete state object, after uWSJTXState, and the same shape for
  the same reason -- docs\DISPLAY_STATE_MODEL_PLAN.md.

  WHAT THIS REPLACES. uRadioPolling.PTTStatusChanged ended with

      SetMainWindowText(mwePTTStatus, PTTStatusString[ActiveRadioPtr.tPTTStatus]);

  and it is reached from ProcessFilteredStatus, which runs on the RADIO POLLING
  THREAD. So a serial reader was naming a control and assigning its caption.
  Under Win32 that was accidentally safe -- SetWindowTextW is a kernel call and
  Windows marshals it to the window's own thread -- and the LCL offers no such
  guarantee, which is why the ElementOnMainThread guard exists. A guard that
  makes wrong code work is weaker than a structure in which it cannot be
  written.

  WHY THIS IS NOT PTTStatusType. The domain records the FACT; the
  view decides what it looks like. PTTStatusType lives in VC.pas and its
  rendering was PTTStatusString in tree.pas -- 'OFF' and 'ON ', trailing space and
  all. Neither belongs here: this layer must not know that the answer is painted
  as text, and it must not reach VC, which pulls in Windows and would fail
  Lint-DomainPurity. The bridge in src\ui\lcl\uStateBridge.pas turns the fact
  back into whatever the main window should show.

  NO LCL, NO WINDOWS, NO mwe* -- enforced by build\Lint-DomainPurity.ps1. }
unit uRadioState;

{$I ..\tr4w.inc}

interface

uses
   uDomainState;

type
   TRadioState = class(TDomainState)
   private
      FKeyedRadio: integer;
      FTXInhibited: boolean;
      function  GetKeyedRadio: integer;
      procedure SetKeyedRadio(const aValue: integer);
      function  GetTXInhibited: boolean;
      procedure SetTXInhibited(const aValue: boolean);
   public
      (* THE RADIO THAT IS KEYED (issue 549): 1 or 2, active or not, 0 for neither.
        Setting it to what it already is notifies nobody. uTXInhibitView sets
        both, on the main thread. *)
      property KeyedRadio: integer read GetKeyedRadio write SetKeyedRadio;
      (* THAT RADIO SAYS IT WILL NOT RADIATE, or the active one when neither is
        keyed: the box says INH. *)
      property TXInhibited: boolean read GetTXInhibited write SetTXInhibited;
   end;

{ THE ONE INSTANCE. A global, as uWSJTXState is, and for the same reason: making
  it an injected dependency would be a second change inside a commit that is
  moving one call off a worker thread. }
var
   RadioState: TRadioState = nil;

implementation

function TRadioState.GetKeyedRadio: integer;
begin
   Lock;
   try
      Result := FKeyedRadio;
   finally
      Unlock;
   end;
end;

procedure TRadioState.SetKeyedRadio(const aValue: integer);
var
   changed: boolean;
begin
   Lock;
   try
      changed := FKeyedRadio <> aValue;
      FKeyedRadio := aValue;
   finally
      Unlock;
   end;

   // OUTSIDE THE LOCK. See TDomainState.NotifyChanged -- a subscriber that
   // called back into the state while the lock was held would deadlock.
   if changed then
      begin
      NotifyChanged;
      end;
end;

function TRadioState.GetTXInhibited: boolean;
begin
   Lock;
   try
      Result := FTXInhibited;
   finally
      Unlock;
   end;
end;

procedure TRadioState.SetTXInhibited(const aValue: boolean);
var
   changed: boolean;
begin
   Lock;
   try
      changed := FTXInhibited <> aValue;
      FTXInhibited := aValue;
   finally
      Unlock;
   end;

   (* Outside the lock, as SetKeyedRadio does. *)
   if changed then
      begin
      NotifyChanged;
      end;
end;

initialization
   RadioState := TRadioState.Create;

finalization
   RadioState.Free;
   RadioState := nil;

end.
