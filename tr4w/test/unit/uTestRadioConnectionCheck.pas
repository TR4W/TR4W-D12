unit uTestRadioConnectionCheck;
{$I ..\..\src\tr4w.inc}

(*
  Issue 437: a serial-only Yaesu FT-857 was saved with the connection type
  network, a blank address and port 0, and every start-up blamed the radio.
  Issue 440 (one part): a new FT-857 profile showed 8N1 where the radio is
  registered 8N2.

  WHAT IS PINNED
    - the pure rule, uRadioConfigStore.RadioConnectionProblemOf, over
      synthetic facts: every problem, every exemption (port 0 with a model
      default, HamLib, an unknown type);
    - the registry-backed form, asked about the FT-857 and the K4 with the
      expectations read from the REGISTRY, not typed here;
    - that the program installs the check into TRadioConfigStore.Validate,
      so it cannot fail open, and that Validate refuses by the radio's name;
    - that every registered model has a frame the editor can show, and the
      FT-857's is 8N2.

  All definitions are synthetic; no file is read or written.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uRadioConfigStore,
   uRadioConnectionCheck, uRadioRegistry, uAppStrings;

type
   TRadioConnectionCheckTests = class(TTestCase)
   protected
      procedure Test_PureRule;
      procedure Test_RegistryBackedRule;
      procedure Test_MessagesNameTheRadioAndTheFix;
      procedure Test_ValidateRefusesThroughTheInstalledCheck;
      procedure Test_RegisteredSerialFrame;
   public
      procedure RunAllTests; override;
   end;

implementation

procedure TRadioConnectionCheckTests.Test_PureRule;
begin
   BeginTest('RadioConnectionProblemOf: each problem and each exemption');

   (* The issue's FT-857: offers serial only, saved as network. The
     connection type is reported first, not the missing address. *)
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '', 0, True, True, False, 0, False) =
             rcpLinkNotOffered, 'serial-only model on network');
   CheckTrue(RadioConnectionProblemOf(rtSerial, '', 0, True, False, True, 9200, False) =
             rcpLinkNotOffered, 'network-only model on serial');

   CheckTrue(RadioConnectionProblemOf(rtNetwork, '', 9200, True, True, True, 9200, False) =
             rcpNoAddress, 'network with a blank address');
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '   ', 9200, True, True, True, 9200, False) =
             rcpNoAddress, 'an address of spaces is blank');

   CheckTrue(RadioConnectionProblemOf(rtNetwork, '192.0.2.10', 0, True, True, True, 9200, False) =
             rcpNone, 'port 0 means the model default, which exists');
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '192.0.2.10', 0, True, True, True, 0, False) =
             rcpNoPort, 'port 0 and no model default');
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '192.0.2.10', 4532, True, True, True, 0, False) =
             rcpNone, 'a typed port needs no default');

   (* HamLib reaches any rig on either link, so "offers" does not apply;
     the address still does. *)
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '192.0.2.10', 4532, True, True, False, 0, True) =
             rcpNone, 'HamLib-driven serial-only model on network');
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '', 4532, True, True, False, 0, True) =
             rcpNoAddress, 'HamLib-driven, blank address');

   (* An unknown or blank type: only the model-free address rule. *)
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '192.0.2.10', 0, False, False, False, 0, False) =
             rcpNone, 'unknown model, address given');
   CheckTrue(RadioConnectionProblemOf(rtNetwork, '', 0, False, False, False, 0, False) =
             rcpNoAddress, 'unknown model, blank address');
   CheckTrue(RadioConnectionProblemOf(rtSerial, '', 0, False, False, False, 0, False) =
             rcpNone, 'unknown model on serial');

   CheckTrue(RadioConnectionProblemOf(rtSerial, '', 0, True, True, False, 0, False) =
             rcpNone, 'serial model on serial: the address is not asked');
end;

procedure TRadioConnectionCheckTests.Test_RegistryBackedRule;
var
   expected: TRadioConnectionProblem;
begin
   BeginTest('RadioConnectionProblemFor: the registry supplies the model facts');

   CheckTrue(IsRegisteredId('FT857'), 'fixture: the FT-857 is registered');
   CheckFalse(SupportsNetworkId('FT857'), 'fixture: the FT-857 offers no network link');
   CheckTrue(RadioConnectionProblemFor('FT857', False, rtNetwork, '', 0) = rcpLinkNotOffered,
             'the issue''s FT-857 definition');
   CheckTrue(RadioConnectionProblemFor('FT857', False, rtSerial, '', 0) = rcpNone,
             'the FT-857 on serial');
   CheckTrue(RadioConnectionProblemFor('FT857', True, rtNetwork, '192.0.2.10', 4532) = rcpNone,
             'the FT-857 driven through HamLib on network');

   CheckTrue(SupportsNetworkId('K4'), 'fixture: the K4 offers a network link');
   CheckTrue(RadioConnectionProblemFor('K4', False, rtNetwork, '', 0) = rcpNoAddress,
             'a K4 on network with no address');
   if RegisteredNetworkPortId('K4') > 0 then
      begin
      expected := rcpNone;
      end
   else
      begin
      expected := rcpNoPort;
      end;
   CheckTrue(RadioConnectionProblemFor('K4', False, rtNetwork, '192.0.2.10', 0) = expected,
             'a K4 on port 0 follows its registered default port');

   CheckTrue(RadioConnectionProblemFor('NOSUCHRADIO', False, rtNetwork, '192.0.2.10', 0) = rcpNone,
             'an unregistered type is not judged on its links');
end;

procedure TRadioConnectionCheckTests.Test_MessagesNameTheRadioAndTheFix;
var
   text: string;
begin
   BeginTest('The sentences name the radio, the model and the fix');

   CheckEquals('', RadioConnectionProblemMessage('Shack 857', 'FT857', False, rtSerial, '', 0),
               'nothing to say for a good definition');

   text := RadioConnectionProblemMessage('Shack 857', 'FT857', False, rtNetwork, '', 0);
   CheckTrue(Pos('Shack 857', text) > 0, 'names the radio: ' + text);
   CheckTrue(Pos(DisplayNameId('FT857'), text) > 0, 'names the model: ' + text);
   CheckTrue(Pos(SRadioConnectionSerial, text) > 0, 'says to choose serial: ' + text);

   text := RadioConnectionProblemMessage('Remote K4', 'K4', False, rtNetwork, '', 0);
   CheckTrue(Pos('Remote K4', text) > 0, 'names the radio: ' + text);
   CheckTrue(Pos('IP address', text) > 0, 'says the address is missing: ' + text);

   (* The start-up log line is never empty: after a failure there is always
     something to say. *)
   CheckTrue(RadioStartupConnectionMessage('Radio 1', 'FT857', False, True, '', 0) <> '',
             'the issue''s start-up case');
   CheckTrue(RadioStartupConnectionMessage('Radio 1', 'NOSUCHRADIO', False, True, '192.0.2.10', 0) <> '',
             'an unknown type still gets a sentence');
   CheckTrue(Pos('NOSUCHRADIO',
                 RadioStartupConnectionMessage('Radio 1', 'NOSUCHRADIO', False, True, '192.0.2.10', 0)) > 0,
             'and it names the type it could not build');
end;

procedure TRadioConnectionCheckTests.Test_ValidateRefusesThroughTheInstalledCheck;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Validate refuses a connection that cannot work, by name');

   (* NOT FAIL-OPEN: without the hook, Validate applies no connection rule. *)
   CheckTrue(Assigned(RadioDefinitionConnectionCheck),
             'uRadioConnectionCheck installs the check');

   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name       := 'Shack 857';
      radio.RegistryId := 'FT857';
      radio.Transport  := rtNetwork;
      radio.IPAddress  := '';
      radio.TCPPort    := 0;
      store.AddRadio(radio, err);

      CheckFalse(store.Validate(err), 'the issue''s definition is refused');
      CheckTrue(Pos('Shack 857', err) > 0, 'and the message names it: ' + err);

      radio.Transport   := rtSerial;
      radio.ControlPort := 'SERIAL 7';
      CheckTrue(store.Validate(err), 'the same radio on serial is valid: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConnectionCheckTests.Test_RegisteredSerialFrame;
var
   ids: TArray<string>;
   i: integer;
begin
   BeginTest('RegisteredSerialFrame: every model has a frame the editor can show');

   CheckEquals('8N2', RegisteredSerialFrame('FT857'),
               'the FT-857 is registered 8N2 (issue 440)');

   ids := RegisteredIds;
   (* Only a model that offers serial: TCI and the other network-only
     radios register SerialParams(0, 0, PARITY_NONE, 0) on purpose. *)
   for i := Low(ids) to High(ids) do
      begin
      if SupportsSerialId(ids[i]) then
         begin
         CheckTrue(RegisteredSerialFrame(ids[i]) <> '',
                   ids[i] + ' has a frame SetSerialFrame accepts');
         end;
      end;
end;

procedure TRadioConnectionCheckTests.RunAllTests;
begin
   Test_PureRule;
   Test_RegistryBackedRule;
   Test_MessagesNameTheRadioAndTheFix;
   Test_ValidateRefusesThroughTheInstalledCheck;
   Test_RegisteredSerialFrame;
end;

end.
