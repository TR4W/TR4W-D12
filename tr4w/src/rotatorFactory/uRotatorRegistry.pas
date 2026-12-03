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
unit uRotatorRegistry;
{$I ..\tr4w.inc}

{
  WHICH ROTATORS EXIST -- the single source of truth, exactly as
  uRadioRegistry is for radios.

  Each driver registers itself in its unit's initialization section. Stable
  IDs are used by the library and the legacy ROTATOR TYPE setting. The legacy
  setting also offers NONE, which has no driver, and leaves out TCP drivers: it
  has nowhere to take a host and TCP port from. A file that already holds such
  an id still loads it unchanged; the turn then logs the missing endpoint.

  SELF-REGISTRATION HAS ONE HAZARD and it is worth naming: a unit dropped from
  the project link registers nothing and fails SILENTLY -- the rotator simply
  is not offered.  RegisteredCount exists so a test can assert the number, the
  same guard uRadioRegistry uses, and that test is what turns a link-order
  accident into a failing build.
}

interface

uses
   SysUtils,
   Generics.Collections,
   uRotatorBase;

type
   { A PLAIN procedure pointer. Each driver registers a named unit-level
     function; none of them captured anything, so the anonymous form bought
     nothing and cost a closure-capable compiler. }
   TRotatorFactoryProc = function (const aSend: TRotatorSendProc): TRotatorBase;

{ Called from a driver unit's initialization. }
procedure RegisterRotator(const aId, aDisplayName: string;
                          const aCreate: TRotatorFactoryProc);

{ Build one, or nil when the id is not registered.  nil is a legitimate answer
  -- an ini naming a rotator this build does not have -- and the caller reports
  it rather than the registry raising into a startup path. }
function CreateRotator(const aId: string; const aSend: TRotatorSendProc): TRotatorBase;

function IsRegistered(const aId: string): boolean;
function RotatorDisplayName(const aId: string): string;

{ Every registered id, in registration order, for a settings drop-down. }
function RegisteredRotatorIds: TArray<string>;
function RegisteredCount: integer;

(* WHETHER A ROTATOR OF THIS TYPE IS ON A SERIAL PORT -- the DRIVER'S answer,
  asked by building one, so no caller keeps a list of type names (a future
  networked rotator answers for itself).  aPreferredBaud is what it uses when
  no baud rate is stated, 0 when there is no default. An unknown id
  reads as serial, the shape most rotators have.  Preferences' Rotators page
  and the setup wizard's rotator page both ask this (issue 334). *)
function RotatorTransportFor(const aId: string; out aPreferredBaud: integer): TRotatorTransport;

implementation

uses
   uSettingsModel;

type
   TRotatorEntry = record
      Id: string;
      DisplayName: string;
      Create: TRotatorFactoryProc;
   end;

var
   GEntries: TList<TRotatorEntry> = nil;

function IndexOfId(const aId: string): integer;
var
   i: integer;
begin
   Result := -1;
   if GEntries = nil then
      begin
      Exit;
      end;
   for i := 0 to GEntries.Count - 1 do
      begin
      if SameText(GEntries[i].Id, aId) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure RegisterRotator(const aId, aDisplayName: string;
                          const aCreate: TRotatorFactoryProc);
var
   e: TRotatorEntry;
begin
   if GEntries = nil then
      begin
      GEntries := TList<TRotatorEntry>.Create;
      end;

   // A DUPLICATE ID IS A DEFECT, and a silent one: whichever unit initialised
   // last would win, and which that is depends on link order.  The radio
   // registry learned this as "a duplicate display name makes a model invisible
   // in the list"; here it would make a rotator answer with another's protocol.
   if IndexOfId(aId) >= 0 then
      begin
      raise Exception.CreateFmt('Rotator "%s" is registered twice', [aId]);
      end;

   e.Id          := aId;
   e.DisplayName := aDisplayName;
   e.Create      := aCreate;
   GEntries.Add(e);
end;

function CreateRotator(const aId: string; const aSend: TRotatorSendProc): TRotatorBase;
var
   i: integer;
begin
   Result := nil;
   i := IndexOfId(aId);
   if i >= 0 then
      begin
      Result := GEntries[i].Create(aSend);
      end;
end;

function IsRegistered(const aId: string): boolean;
begin
   Result := IndexOfId(aId) >= 0;
end;

function RotatorDisplayName(const aId: string): string;
var
   i: integer;
begin
   Result := '';
   i := IndexOfId(aId);
   if i >= 0 then
      begin
      Result := GEntries[i].DisplayName;
      end;
end;

function RegisteredRotatorIds: TArray<string>;
var
   i: integer;
begin
   if GEntries = nil then
      begin
      Result := nil;
      Exit;
      end;
   SetLength(Result, GEntries.Count);
   for i := 0 to GEntries.Count - 1 do
      begin
      Result[i] := GEntries[i].Id;
      end;
end;

function RotatorTransportFor(const aId: string; out aPreferredBaud: integer): TRotatorTransport;
var
   drv: TRotatorBase;
begin
   Result := rotSerial;
   aPreferredBaud := 0;
   drv := CreateRotator(aId, nil);
   if drv = nil then
      begin
      Exit;
      end;
   try
      Result := drv.Transport;
      if Result = rotSerial then
         begin
         aPreferredBaud := drv.PreferredBaudRate;
         end;
   finally
      drv.Free;
   end;
end;

function RegisteredCount: integer;
begin
   if GEntries = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := GEntries.Count;
      end;
end;

function RotatorTypeVocabulary: TArray<string>;
var
   ids: TArray<string>;
   i, count, baud: integer;
begin
   ids := RegisteredRotatorIds;
   Result := nil;
   SetLength(Result, Length(ids) + 1);
   Result[0] := 'NONE';
   count := 1;
   for i := 0 to High(ids) do
      begin
      if RotatorTransportFor(ids[i], baud) <> rotTCP then
         begin
         Result[count] := ids[i];
         Inc(count);
         end;
      end;
   SetLength(Result, count);
end;

initialization
   // Read the registry when settings ask, after the drivers have registered.
   RegisterSettingAllowedValuesProvider('Rotator.RotatorType', @RotatorTypeVocabulary);

finalization
   FreeAndNil(GEntries);

end.
