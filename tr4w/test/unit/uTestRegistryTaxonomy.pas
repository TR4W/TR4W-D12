unit uTestRegistryTaxonomy;
{$I ..\..\src\tr4w.inc}

{
  Pins the registry-derived taxonomy that replaced the InitRadios sets.

  Until 2026-07-30 LOGRADIO.InitRadios hand-maintained four manufacturer /
  transport sets (ICOMRadios, KenwoodRadios, YaesuRadios, HamLibONLYRadios).
  They are retired: the registry answers those questions now.  This unit pins
  the two derivations against the sets' last hand-maintained contents, so a
  registration change that silently alters the taxonomy fails here instead of
  surfacing as a mis-routed radio.

  IsHamLibOnly: a real model with no factory registration has no native CAT
  path, so it can only be driven through HamLib.  The last hand-maintained
  HamLibONLYRadios was [FLRIG, TRXMANAGER, FT757GXII, EXPERTTCI, ACLOG,
  HAMLIBANY, FT736R].

  FT736R history (moved here from InitRadios when the set was deleted): TR4W
  never had a read path for it.  pFT736R wrote one 5-byte CAT-enable frame and
  returned -- no ReadFromCOMPort, and no repeat loop, so the polling thread
  exited immediately and no frequency or mode ever arrived.  (Identical in the
  D7 tree, so this was an unfinished driver, not a port regression; it also
  wrote the FT-767 enable string, apparently copy-pasted.)  HamLib supports the
  radio properly (hamlibID 1010), so it is routed there rather than carrying a
  stub forward into the factory -- which is why it is deliberately NOT
  registered.

  ManufacturerOf: first word of the registered display name.  The Yaesu check
  replaces the YaesuRadios membership test in LOGK1EA's keyer-stop-bits
  warning.  Two knowing divergences from the old set, both log-message-only:
    - FT736R: was in YaesuRadios but has no registration, so ManufacturerOf
      returns '' -- the warning no longer fires for it.  It is HamLib-only;
      its keyer config was never meaningful.
    - FT100: was NOT in YaesuRadios (an omission -- it is a Yaesu), so the
      warning now fires for it too.
}

interface

uses
   SysUtils, Classes, TypInfo, uTR4WTestFramework, uRadioRegistry, VC,
   uFactoryRadioBase, uRadioIcomBase;

type
   TRegistryTaxonomyTests = class(TTestCase)
   protected
      procedure Test_IsHamLibOnly_MatchesRetiredSet;
      procedure Test_ManufacturerOf_YaesuMatchesRetiredSet;
      procedure Test_ManufacturerOf_EmptyForUnregistered;
      procedure Test_HamLibOnlyRegistrations;
      procedure Test_NetworkCredentialsArePinned;
      procedure Test_EveryNetworkRadioDeclaresCredentialsEitherWay;
      procedure Test_ConfigTokensAreTheEnumNamesOrDeclared;
      procedure Test_ARadioThatCanBeFoundRegistersItsSearch;
      procedure Test_AutoInfoLevelIsDeclaredByLink;
      procedure Test_OperatorSettingsAreDeclared;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   // The last hand-maintained contents of the retired sets, copied verbatim so
   // the derivation is compared against the historical fact, not against itself.
   RetiredHamLibONLYRadios: InterfacedRadioTypeSet =
      [FLRIG, TRXMANAGER, FT757GXII, EXPERTTCI, ACLOG, HAMLIBANY, FT736R];
   RetiredYaesuRadios: InterfacedRadioTypeSet =
      [FTDX10, FTDX101, FTX1F, FT450, FT710, FT736R, FT747GX, FT767, FT817,
       FT818, FT840, FT847, FT857, FT890, FT891, FT897, FT900, FT920,
       FT950, FT990, FT991, FT1000, FT1000MP, FT1200, FT2000,
       FTDX3000, FTDX5000, FTDX9000];
   // Knowing divergences from the retired YaesuRadios set (see unit header):
   // - FT100: a Yaesu the old set simply omitted -- the keyer warning now
   //   correctly covers it.
   // - FT757GXII: a Yaesu the old set omitted because it was HamLib-only;
   //   since the bridges registered (2026-07-30) its display name declares
   //   the manufacturer, so the warning covers it too.
   // (FT736R left this list the same day: once registered as
   // 'Yaesu FT-736R (via HamLib)' it AGREES with the retired set again.)
   KnownYaesuDivergences: InterfacedRadioTypeSet = [FT100, FT757GXII];
   // Knowing divergences from the retired HamLibONLYRadios set: models that
   // have since gained a NATIVE driver and so are no longer HamLib-only.
   // - FLRIG: uRadioFLRig, the XML-RPC driver (issue 5, 2026-11-22).  It keeps
   //   HamLib id 4 on its registration, pinned below, so "Drive through
   //   HamLib" still reaches the bridge.
   KnownHamLibOnlyDivergences: InterfacedRadioTypeSet = [FLRIG];

procedure TRegistryTaxonomyTests.Test_IsHamLibOnly_MatchesRetiredSet;
var
   m: InterfacedRadioType;
   wrong: string;
begin
   BeginTest('IsHamLibOnly = membership of the retired HamLibONLYRadios set');
   wrong := '';
   for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
      begin
      if m = NoInterfacedRadio then
         begin
         // Not a radio: must be neither registered nor HamLib-only.
         if IsHamLibOnly(m) then
            begin
            wrong := wrong + 'NoInterfacedRadio reported HamLib-only; ';
            end;
         Continue;
         end;
      if m in KnownHamLibOnlyDivergences then
         begin
         // Native now: it must NOT read HamLib-only, and it must still be
         // registered -- otherwise the divergence would hide a lost radio.
         if IsHamLibOnly(m) or (not IsRegistered(m)) then
            begin
            wrong := wrong + Format('%s: expected native and registered; ', [RadioTypeToken(m)]);
            end;
         Continue;
         end;
      if IsHamLibOnly(m) <> (m in RetiredHamLibONLYRadios) then
         begin
         wrong := wrong + Format('%s: IsHamLibOnly=%s, retired set says %s; ',
            [RadioTypeToken(m),
             BoolToStr(IsHamLibOnly(m), True),
             BoolToStr(m in RetiredHamLibONLYRadios, True)]);
         end;
      end;
   CheckEquals('', wrong, wrong);
end;

procedure TRegistryTaxonomyTests.Test_ManufacturerOf_YaesuMatchesRetiredSet;
var
   m: InterfacedRadioType;
   isYaesu: boolean;
   wrong: string;
begin
   BeginTest('ManufacturerOf=''Yaesu'' = the retired YaesuRadios set (2 known divergences)');
   wrong := '';
   for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
      begin
      if m in KnownYaesuDivergences then
         begin
         Continue;
         end;
      isYaesu := ManufacturerOf(m) = 'Yaesu';
      if isYaesu <> (m in RetiredYaesuRadios) then
         begin
         wrong := wrong + Format('%s: ManufacturerOf=''%s'', retired set says Yaesu=%s; ',
            [RadioTypeToken(m), ManufacturerOf(m),
             BoolToStr(m in RetiredYaesuRadios, True)]);
         end;
      end;
   CheckEquals('', wrong, wrong);
end;

procedure TRegistryTaxonomyTests.Test_ManufacturerOf_EmptyForUnregistered;
begin
   // Since the bridges registered (2026-07-30) every real model has a display
   // name; only the not-a-radio sentinel derives nothing.
   BeginTest('ManufacturerOf is '''' only for NoInterfacedRadio');
   CheckEquals('', ManufacturerOf(NoInterfacedRadio), 'NoInterfacedRadio is not a radio');
   CheckEquals('FLRig', ManufacturerOf(FLRIG), 'bridges carry display names now');
end;

procedure TRegistryTaxonomyTests.Test_HamLibOnlyRegistrations;
var
   m: InterfacedRadioType;
   bad: string;

   procedure CheckID(model: InterfacedRadioType; want: Integer; const why: string);
   begin
      if RegisteredHamLibID(model) <> want then
         begin
         bad := bad + Format('%s: hamlibID %d, want %d (%s); ',
            [RadioTypeToken(model), RegisteredHamLibID(model), want, why]);
         end;
   end;

begin
   // The seven HamLib-only rows registered by uRadioHamLibOnly: each must be
   // registered, flagged, and carry its riglist.h default rig_model verbatim
   // from the legacy RadioParametersArray (HAMLIBANY's 1 is a placeholder --
   // the RADIO n HAMLIB ID config supplies the real one at connect).
   BeginTest('the seven HamLib-only models register with their default rig_models');
   bad := '';
   for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
      begin
      if (m in RetiredHamLibONLYRadios) and (not IsRegistered(m)) then
         begin
         bad := bad + RadioTypeToken(m) + ': not registered; ';
         end;
      end;
   CheckID(FLRIG, 4, 'RIG_MODEL_FLRIG');
   CheckID(TRXMANAGER, 5, 'RIG_MODEL_TRXMANAGER_RIG');
   CheckID(EXPERTTCI, 7, 'RIG_MODEL_TCI1X');
   CheckID(ACLOG, 8, 'RIG_MODEL_ACLOG');
   CheckID(HAMLIBANY, 1, 'placeholder; config supplies the real ID');
   CheckID(FT736R, 1010, 'RIG_MODEL_FT736R');
   CheckID(FT757GXII, 1007, 'RIG_MODEL_FT757GX2');
   // And a native radio must NOT carry a hamlib-only registration.
   if IsHamLibOnly(IC7300) then
      begin
      bad := bad + 'IC7300 flagged hamlibOnly; ';
      end;
   CheckEquals('', bad, bad);
end;

{ WHICH NETWORK RADIOS AUTHENTICATE -- exhaustive, and it fails on a radio that
  is not listed.

  "Network" and "wants a username" are different questions. The Elecraft K4 is
  reached over TCP 9200 with no login; every network Icom and both Kenwood LAN
  radios want user and password. The radio editor greys the credential fields on
  what the registry says here, so a model that forgets to declare it offers no
  fields and then cannot log in -- a silent failure that looks like a network
  fault rather than a missing declaration.

  The list is the AUTHORITY, not a sample: the second test below fails if any
  network-capable radio is missing from it, so adding one forces a decision. }
const
   { ENUM RADIOS ONLY. An id-only radio (RegisterRadioById) has no member here
     to name, so this list cannot see one and the loop that walks it does not
     either -- the IC-7110 declares its credentials and is invisible to this
     pin. That is a real gap for id-only network radios and it grows as more
     radios move off the enum; the check wants re-expressing over RegisteredIds
     when they do. }
   CREDENTIALED_NETWORK_RADIOS: array[0..11] of InterfacedRadioType =
      (IC705, IC7300MK2, IC7600, IC7610, IC7700, IC7760, IC7850, IC7851, IC905,
       IC9700, TS890, TS990);

   { Network-capable and deliberately WITHOUT credentials. Named rather than
     merely absent, so "nobody looked at this one" cannot masquerade as "this one
     does not authenticate". }
   OPEN_NETWORK_RADIOS: array[0..2] of InterfacedRadioType = (K4, FLEX, FLRIG);

function InSet(model: InterfacedRadioType;
               const list: array of InterfacedRadioType): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(list) to High(list) do
      begin
      if list[i] = model then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TRegistryTaxonomyTests.Test_NetworkCredentialsArePinned;
var
   m: InterfacedRadioType;
   expected: boolean;
begin
   for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
      begin
      if not IsRegistered(m) then
         begin
         Continue;
         end;

      expected := InSet(m, CREDENTIALED_NETWORK_RADIOS);
      Check(RegisteredNetworkCredentials(m) = expected,
            Format('%s: the registry says credentials=%s, the pinned list says %s',
                   [DisplayName(m),
                    BoolToStr(RegisteredNetworkCredentials(m), True),
                    BoolToStr(expected, True)]));
      end;
end;

procedure TRegistryTaxonomyTests.Test_EveryNetworkRadioDeclaresCredentialsEitherWay;
var
   m: InterfacedRadioType;
begin
   // A NETWORK radio must appear in one list or the other. Being in neither
   // means nobody decided, and the default (no credentials) would quietly become
   // the answer.
   for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
      begin
      if (not IsRegistered(m)) or (RegisteredNetworkPort(m) <= 0) then
         begin
         Continue;
         end;

      Check(InSet(m, CREDENTIALED_NETWORK_RADIOS) or InSet(m, OPEN_NETWORK_RADIOS),
            Format('%s is a network radio (port %d) but appears in neither the ' +
                   'credentialed nor the open list -- say which it is',
                   [DisplayName(m), RegisteredNetworkPort(m)]));
      end;
end;

procedure TRegistryTaxonomyTests.Test_ConfigTokensAreTheEnumNamesOrDeclared;
{ THE REGRESSION PIN FOR A REAL DEFECT, found 2026-08-28.

  'RADIO ONE MODEL = TS450' is matched against the token list and the INDEX of
  the hit becomes the enum value. LOGRADIO used to hold that list by hand,
  beside the enum in VC.pas -- two copies of one thing. It was missing TS140
  and carried a TS530 the enum never had, so four Kenwoods were off by one: a
  config saying TS440 selected the TS-140 driver, TS450 selected the TS-440,
  and TS140 could not be selected at all. Nothing failed. The names simply
  lined up against the wrong radios.

  The token is derived from the enum now, so that class of drift is gone. What
  is still possible is a careless MarkConfigToken, which is what this pins:
  every token is either the enum name or one of the handful deliberately
  declared, and no two models share one. }
var
   m:     InterfacedRadioType;
   token: string;
   seen:  TStringList;
   bad:   string;
   n:     integer;
begin
   BeginTest('every config token is the enum name, or a declared exception, and unique');
   bad := '';
   n := 0;
   seen := TStringList.Create;
   try
      seen.Sorted := True;
      for m := Low(InterfacedRadioType) to High(InterfacedRadioType) do
         begin
         if (m <> NoInterfacedRadio) and (not IsRegistered(m)) then
            begin
            Continue;
            end;
         token := RadioTypeToken(m);
         Inc(n);
         if token = '' then
            begin
            bad := bad + GetEnumName(TypeInfo(InterfacedRadioType), Ord(m)) + ': empty; ';
            end
         else if seen.IndexOf(token) >= 0 then
            begin
            bad := bad + token + ': duplicated; ';
            end
         else
            begin
            seen.Add(token);
            end;
         end;
   finally
      seen.Free;
   end;

   { The four the old table got wrong. Spelled out rather than derived, so this
     still fails if someone reintroduces a hand-maintained list. }
   CheckEquals('TS140', RadioTypeToken(TS140), 'TS140 token');
   CheckEquals('TS440', RadioTypeToken(TS440), 'TS440 token');
   CheckEquals('TS450', RadioTypeToken(TS450), 'TS450 token');
   CheckEquals('TS480', RadioTypeToken(TS480), 'TS480 token');

   { The deliberate exceptions -- existing configs spell these differently and
     must keep parsing. }
   CheckEquals('NONE',        RadioTypeToken(NoInterfacedRadio), 'no-radio token');
   CheckEquals('IC910H',      RadioTypeToken(IC910),      'IC910 token');
   CheckEquals('FTX-1',       RadioTypeToken(FTX1F),      'FTX1F token');
   CheckEquals('TRX-MANAGER', RadioTypeToken(TRXMANAGER), 'TRXMANAGER token');
   CheckEquals('HAMLIB-ANY',  RadioTypeToken(HAMLIBANY),  'HAMLIBANY token');

   { Guard the guard: an empty loop would report no duplicates at all. }
   CheckTrue((n > 90) and (bad = ''),
             Format('checked %d tokens; problems: %s', [n, bad]));
end;

procedure TRegistryTaxonomyTests.Test_ARadioThatCanBeFoundRegistersItsSearch;
(* BY ID, over every radio. The IC-7110 has no enum member, and its Discover
  button did nothing because the search was chosen by enum (2026-12-27). *)
const
   FOUND_ON_THE_NETWORK: array[0..12] of string =
      ('K4', 'FLEX', 'IC705', 'IC7110', 'IC7300MK2', 'IC7600', 'IC7610', 'IC7700',
       'IC7760', 'IC7850', 'IC7851', 'IC905', 'IC9700');
var
   ids: TArray<string>;
   i, k: integer;
   expected, refused: boolean;
   none: TStringList;
begin
   ids := RegisteredIds;
   for i := 0 to High(ids) do
      begin
      expected := False;
      for k := 0 to High(FOUND_ON_THE_NETWORK) do
         begin
         expected := expected or (ids[i] = FOUND_ON_THE_NETWORK[k]);
         end;
      Check(RegisteredDiscoverableId(ids[i]) = expected,
            ids[i] + ': registers a network search only when it is on the pinned list');
      Check((not expected) or SupportsNetworkId(ids[i]),
            ids[i] + ': a radio that can be found has a network link');
      end;

   (* A K3 has no search: asking for one is refused, not answered "none found". *)
   none := TStringList.Create;
   try
      refused := False;
      try
         DiscoverRadios('K3', none);
      except
         on E: Exception do
            begin
            refused := True;
            end;
      end;
      Check(refused, 'a search that is not registered is refused');
   finally
      none.Free;
   end;
end;

procedure TRegistryTaxonomyTests.Test_AutoInfoLevelIsDeclaredByLink;
var
   ids: TArray<string>;
   i: integer;
begin
   ids := RegisteredIds;
   for i := 0 to High(ids) do
      begin
      Check(UsesAutoInfoLevel(ids[i], rlSerial) =
            ((ids[i] = 'K2') or (ids[i] = 'K3') or (ids[i] = 'KX3') or (ids[i] = 'K4')),
            ids[i] + ': auto-info level on serial');
      Check(not UsesAutoInfoLevel(ids[i], rlNetwork),
            ids[i] + ': no radio takes the auto-info level over the network');
      end;
end;

type
   (* What the driver does with the two settings, as its own code asks it. *)
   TIcomAccess = class(TIcomRadio);

procedure TRegistryTaxonomyTests.Test_OperatorSettingsAreDeclared;
(* THE DRIVER DECIDES: an Icom that sends no filter byte (IC-718, IC-706 family,
  IC-7000) or has no data mode must not offer the setting. The settings are
  Icom's: a radio of another maker on an Icom driver (Omni VI) offers neither. *)
var
   ids: TArray<string>;
   i: integer;
   radio: TFactoryRadioBase;
   usesFilter: boolean;
   usesDataMode: boolean;
begin
   ids := RegisteredIds;
   for i := 0 to High(ids) do
      begin
      usesFilter := False;
      usesDataMode := False;
      radio := CreateInstanceId(ids[i]);
      try
         if (radio is TIcomRadio) and
            (Pos('Icom ', DisplayNameId(ids[i])) = 1) then
            begin
            usesFilter := TIcomAccess(radio).FModeSetIncludesFilter;
            usesDataMode := TIcomAccess(radio).SupportsDataMode;
            end;
      finally
         radio.Free;
      end;
      Check(HasRadioSetting(ids[i], rsFilterNumber) = usesFilter, ids[i] + ': filter number');
      Check(HasRadioSetting(ids[i], rsDataModeID) = usesDataMode, ids[i] + ': data mode ID');
      Check(HasRadioSetting(ids[i], rsCWReverse) = (ids[i] = 'FT1000MP'),
            ids[i] + ': CW reverse');
      Check((DefaultTCIServerPort(ids[i]) > 0) = (ids[i] = 'TCI'), ids[i] + ': TCI client');
      end;

   Check(not HasRadioSetting('IC718', rsFilterNumber), 'the IC-718 takes no filter');
   Check(not HasRadioSetting('IC7000', rsDataModeID), 'the IC-7000 driver has no data mode');
   Check(HasRadioSetting('IC7110', rsFilterNumber), 'the IC-7110 takes a filter');
end;

procedure TRegistryTaxonomyTests.RunAllTests;
begin
   Test_IsHamLibOnly_MatchesRetiredSet;
   Test_ManufacturerOf_YaesuMatchesRetiredSet;
   Test_ManufacturerOf_EmptyForUnregistered;
   Test_HamLibOnlyRegistrations;
   Test_NetworkCredentialsArePinned;
   Test_EveryNetworkRadioDeclaresCredentialsEitherWay;
   Test_ConfigTokensAreTheEnumNamesOrDeclared;
   Test_ARadioThatCanBeFoundRegistersItsSearch;
   Test_AutoInfoLevelIsDeclaredByLink;
   Test_OperatorSettingsAreDeclared;
end;

end.
