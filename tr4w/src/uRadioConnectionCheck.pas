(*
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
*)
unit uRadioConnectionCheck;
{$I tr4w.inc}

(* CAN THIS RADIO DEFINITION CONNECT AS SAVED? (issue 437)

  The rule is uRadioConfigStore.RadioConnectionProblemOf, which is pure and
  takes the MODEL's facts as parameters because the store is registry-free.
  This unit is where those facts come from: the registry, asked by the
  radio's registry id -- which links the model offers, its default network
  port, and whether it is driven through HamLib. Nothing here asks which
  model a radio is; it asks what the model DECLARED at registration.

  Three callers, one rule:
    - the radio editor, from its controls, before it writes the definition;
    - TRadioConfigStore.Validate, through the hook this unit installs, so a
      definition that arrived without the editor (wizard, legacy import, a
      hand-edited file) is refused at the next save, by name;
    - LOGRADIO's start-up path, so the log names the connection that is
      wrong instead of blaming the radio. *)

interface

uses
   uRadioConfigStore;

(* The problem for a definition's connection fields, given as values so the
  editor can ask before it writes anything. *)
function RadioConnectionProblemFor(const aRegistryId: string;
                                   const aUseHamLib: boolean;
                                   const aTransport: TRadioTransport;
                                   const aAddress: string;
                                   const aPort: integer): TRadioConnectionProblem;

(* The operator's sentence for those values, or '' when they can connect. *)
function RadioConnectionProblemMessage(const aRadioName: string;
                                       const aRegistryId: string;
                                       const aUseHamLib: boolean;
                                       const aTransport: TRadioTransport;
                                       const aAddress: string;
                                       const aPort: integer): string;

(* The same for a whole definition. This is the function installed as
  uRadioConfigStore.RadioDefinitionConnectionCheck. *)
function RadioDefinitionConnectionProblem(const aRadio: TRadioDefinition): string;

(* FOR THE START-UP LOG, when no driver was built: the connection problem
  when there is one, else the sentence that the type has no driver on that
  connection. Never '' -- it is only asked after a failure. Takes a boolean
  for the connection so LOGRADIO need not link uRadioConfigStore. *)
function RadioStartupConnectionMessage(const aRadioName: string;
                                       const aRegistryId: string;
                                       const aUseHamLib: boolean;
                                       const aIsNetwork: boolean;
                                       const aAddress: string;
                                       const aPort: integer): string;

implementation

uses
   SysUtils,
   uAppStrings,
   uRadioRegistry;

function RadioConnectionProblemFor(const aRegistryId: string;
                                   const aUseHamLib: boolean;
                                   const aTransport: TRadioTransport;
                                   const aAddress: string;
                                   const aPort: integer): TRadioConnectionProblem;
var
   known: boolean;
begin
   known := (aRegistryId <> '') and IsRegisteredId(aRegistryId);
   Result := RadioConnectionProblemOf(aTransport,
                                      aAddress,
                                      aPort,
                                      known,
                                      known and SupportsSerialId(aRegistryId),
                                      known and SupportsNetworkId(aRegistryId),
                                      RegisteredNetworkPortId(aRegistryId),
                                      RadioDrivenThroughHamLib(aRegistryId, aUseHamLib));
end;

function RadioConnectionProblemMessage(const aRadioName: string;
                                       const aRegistryId: string;
                                       const aUseHamLib: boolean;
                                       const aTransport: TRadioTransport;
                                       const aAddress: string;
                                       const aPort: integer): string;
begin
   Result := RadioConnectionProblemText(
                RadioConnectionProblemFor(aRegistryId, aUseHamLib, aTransport,
                                          aAddress, aPort),
                aRadioName,
                DisplayNameId(aRegistryId),
                aTransport);
end;

function RadioDefinitionConnectionProblem(const aRadio: TRadioDefinition): string;
begin
   Result := '';
   if aRadio = nil then
      begin
      Exit;
      end;
   Result := RadioConnectionProblemMessage(aRadio.Name,
                                           aRadio.RegistryId,
                                           aRadio.UseHamLib,
                                           aRadio.Transport,
                                           aRadio.IPAddress,
                                           aRadio.TCPPort);
end;

function RadioStartupConnectionMessage(const aRadioName: string;
                                       const aRegistryId: string;
                                       const aUseHamLib: boolean;
                                       const aIsNetwork: boolean;
                                       const aAddress: string;
                                       const aPort: integer): string;
var
   transport: TRadioTransport;
   connectionName: string;
begin
   if aIsNetwork then
      begin
      transport := rtNetwork;
      connectionName := SRadioConnectionNetwork;
      end
   else
      begin
      transport := rtSerial;
      connectionName := SRadioConnectionSerial;
      end;

   Result := RadioConnectionProblemMessage(aRadioName, aRegistryId, aUseHamLib,
                                           transport, aAddress, aPort);
   if Result = '' then
      begin
      Result := UnicodeFormat(SRadioConnNoDriver,
                              [aRadioName, aRegistryId, connectionName]);
      end;
end;

initialization
   RadioDefinitionConnectionCheck := RadioDefinitionConnectionProblem;

end.
