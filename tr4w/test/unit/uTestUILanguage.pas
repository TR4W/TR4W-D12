unit uTestUILanguage;

(* THE DISPLAY LANGUAGE -- the precedence, the early read, the setting, and
  the list Preferences offers.

  NY4I, 2026-09-19: a Mac has no practical command line, so an operator needs
  a way to choose the language in the UI that overrides the system's. The
  precedence is a --lang switch, then the Language setting, then the OS, then
  the compiled-in English (uUILanguage.ChooseUILanguage).

  THE EARLY READ IS THE PART MOST LIKELY TO REGRESS. The catalogue is loaded
  before LoadSettingsForStartup, so the setting is read straight from the file
  by uTR4WConfigFile.StartupUILanguage -- and a blank or broken file must fall
  through to the OS rather than stop the program.

  THE VOCABULARY COMES FROM THE CATALOGUES THE BINARY CARRIES. This test
  binary links the same tr4w_languages.res the app does, so what it checks is
  what ships. The macOS preferred-language arm of SystemUILanguage cannot run
  here; it was proven natively on mac-ci (2026-09-19). *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TUILanguageTests = class(TTestCase)
   protected
      procedure Test_TheSwitchBeatsTheSetting;
      procedure Test_TheSettingBeatsTheSystem;
      procedure Test_AnEmptySettingFollowsTheSystem;
      procedure Test_NothingAtAllIsEnglish;
      procedure Test_AnUnknownSettingFallsBackAndSaysSo;
      procedure Test_TheSettingIsCaseFolded;
      procedure Test_LanguagePartOfALocale;
      procedure Test_TheSystemCodeRepairsTheWindowsSpellings;
      procedure Test_TheSystemCodeKeepsARegionOnlyWhereACatalogueHasOne;
      procedure Test_EverySystemCodeNamesACatalogueThatShips;
      procedure Test_TheEarlyReadFindsTheSetting;
      procedure Test_TheEarlyReadWithNoSettingIsEmpty;
      procedure Test_ABlankOrBrokenFileFallsThrough;
      procedure Test_TheSettingRoundTripsThroughJSON;
      procedure Test_TheCommandAcceptsOnlyWhatShips;
      procedure Test_TheListComesFromTheEmbeddedCatalogues;
      procedure Test_EachLanguageIsShownInItsOwnName;
      procedure Test_NoCatalogueCreditsTheEnglishAuthor;
      procedure Test_EveryIdentifierReachesTheEmbeddedCatalogue;
      procedure Test_ALineBreakSurvivesTheEmbeddedCatalogue;
      procedure Test_ALooseCatalogueIsNamedWithItsDate;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes, DateUtils, uJSON, uSettingsModel, uSettingsRegistry,
   uSettingsDeclarations, uTR4WConfigFile, uUILanguage, uEmbeddedTranslations,
   uTR4WStrings;

(* A stub catalogue list: German and English only. *)
function OnlyGermanAndEnglish(const aCode: string): boolean;
begin
   Result := (aCode = 'de') or (aCode = 'en');
end;

function TempSettingsFile: string;
begin
   Result := IncludeTrailingPathDelimiter(GetTempDir) +
             Format('tr4w-uilanguage-%d.json', [Random(1000000000)]);
end;

procedure WriteText(const aFileName, aText: string);
var
   f: TextFile;
begin
   AssignFile(f, aFileName);
   Rewrite(f);
   try
      Write(f, aText);
   finally
      CloseFile(f);
   end;
end;

(* The file and the .bad copy ReadRootOrEmpty makes of one that will not
  parse. *)
procedure RemoveSettingsFile(const aFileName: string);
begin
   if FileExists(aFileName) then
      begin
      DeleteFile(aFileName);
      end;
   if FileExists(aFileName + '.bad') then
      begin
      DeleteFile(aFileName + '.bad');
      end;
end;

(* ---------------------------------------------------------------------
  THE PRECEDENCE.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_TheSwitchBeatsTheSetting;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('a --lang switch beats the Language setting and the OS');
   CheckEquals('es', ChooseUILanguage('es', 'de', 'fr', @OnlyGermanAndEnglish,
                                      source, refused), 'the switch wins');
   CheckTrue(source = ulsSwitch, 'and says so');
   CheckFalse(refused, 'the setting was not consulted, so not refused');
end;

procedure TUILanguageTests.Test_TheSettingBeatsTheSystem;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('the Language setting beats the operating system');
   CheckEquals('de', ChooseUILanguage('', 'de', 'fr', @OnlyGermanAndEnglish,
                                      source, refused), 'the setting wins');
   CheckTrue(source = ulsSetting, 'and says so');

   (* ENGLISH IS A CHOICE, not an absence: an operator on a German Mac who
     wants English sets 'en', and it must beat the OS. *)
   CheckEquals('en', ChooseUILanguage('', 'en', 'de', @OnlyGermanAndEnglish,
                                      source, refused),
               'English chosen explicitly beats a German OS');
   CheckTrue(source = ulsSetting, 'from the setting');
end;

procedure TUILanguageTests.Test_AnEmptySettingFollowsTheSystem;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('an empty setting is "System default" and follows the OS');
   CheckEquals('fr', ChooseUILanguage('', '', 'fr', @OnlyGermanAndEnglish,
                                      source, refused), 'the OS supplies it');
   CheckTrue(source = ulsSystem, 'from the system');
   CheckFalse(refused, 'empty is not a refusal');

   CheckEquals('fr', ChooseUILanguage('', '   ', 'fr', @OnlyGermanAndEnglish,
                                      source, refused), 'blank is empty too');
   CheckFalse(refused, 'blank is not a refusal either');
end;

procedure TUILanguageTests.Test_NothingAtAllIsEnglish;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('no switch, no setting, no locale: the compiled-in English');
   CheckEquals('', ChooseUILanguage('', '', '', @OnlyGermanAndEnglish,
                                    source, refused),
               ''''' is what the loader reads as the compiled-in English');
   CheckTrue(source = ulsNone, 'from nothing');
end;

procedure TUILanguageTests.Test_AnUnknownSettingFallsBackAndSaysSo;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('a setting this build cannot load falls back to the OS, reported');
   CheckEquals('fr', ChooseUILanguage('', 'xx', 'fr', @OnlyGermanAndEnglish,
                                      source, refused),
               'the OS, not English and not "xx"');
   CheckTrue(source = ulsSystem, 'from the system');
   CheckTrue(refused, 'and the refusal is reported for the log');

   CheckEquals('', ChooseUILanguage('', 'xx', '', @OnlyGermanAndEnglish,
                                    source, refused),
               'no OS either: English');
   CheckTrue(refused, 'still reported');

   CheckEquals('fr', ChooseUILanguage('', 'de', 'fr', nil, source, refused),
               'with no availability test at all, nothing is taken on trust');
   CheckTrue(refused, 'and that is reported, not a crash');
end;

procedure TUILanguageTests.Test_TheSettingIsCaseFolded;
var
   source: TUILanguageSource;
   refused: boolean;
begin
   BeginTest('a hand-edited setting in any case still selects its catalogue');
   CheckEquals('de', ChooseUILanguage('', ' DE ', 'fr', @OnlyGermanAndEnglish,
                                      source, refused), 'DE is de');
   CheckTrue(source = ulsSetting, 'from the setting');
end;

procedure TUILanguageTests.Test_LanguagePartOfALocale;
begin
   BeginTest('the language half of a locale id');
   CheckEquals('de', LanguagePartOf('de_DE'), 'POSIX');
   CheckEquals('de', LanguagePartOf('de-US'), 'a macOS preferred language');
   CheckEquals('zh', LanguagePartOf('zh-Hans-CN'), 'with a script');
   CheckEquals('fr', LanguagePartOf('fr_FR.UTF-8'), 'with a code set');
   CheckEquals('pt', LanguagePartOf('PT'), 'bare, and case-folded');
   CheckEquals('', LanguagePartOf(''), 'nothing');
end;

(* ---------------------------------------------------------------------
  THE OS ANSWER -> THE CATALOGUE CODE.

  SystemUILanguage cannot be tested here: it reports whatever THIS machine
  is set to, and nobody has a Japanese Windows install to hand. So the part
  that can be got wrong is a pure function -- given the raw string the
  platform hands back, which catalogue does it name.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_TheSystemCodeRepairsTheWindowsSpellings;
begin
   BeginTest('the three spellings that silently cost an operator his language');

   (* FPC'S gettext DERIVES THE CODE FROM LOCALE_SABBREVLANGNAME and takes
     the first two letters (gettext.pp:298-299), so a Japanese, Mongolian or
     Chinese Windows answered 'jp', 'mo' and 'ch' -- none of which names a
     catalogue, so all three got English with nothing said. The display
     language is asked first now, but these spellings still arrive from a
     stored setting or a hand-typed switch. *)
   CheckEquals('ja', SystemLanguageCode('jp'), 'JPN truncated is Japanese');
   CheckEquals('mn', SystemLanguageCode('mo'), 'MON truncated is Mongolian');
   CheckEquals('zh_cn', SystemLanguageCode('ch'), 'CHS truncated is Chinese');

   (* The ISO 639-2 three-letter spellings of the same three. *)
   CheckEquals('ja', SystemLanguageCode('jpn'), 'jpn');
   CheckEquals('mn', SystemLanguageCode('mon'), 'mon');
   CheckEquals('zh_cn', SystemLanguageCode('chs'), 'chs is Simplified');
   CheckEquals('zh_tw', SystemLanguageCode('cht'), 'cht is Traditional');

   (* AND THE ORDINARY CASES STILL WORK, which is the other half of the
     claim: the repair must not disturb a locale that was already right. *)
   CheckEquals('de', SystemLanguageCode('de-DE'), 'German');
   CheckEquals('es', SystemLanguageCode('es-ES'), 'Spanish');
   CheckEquals('en', SystemLanguageCode('en-US'), 'English');
   CheckEquals('ja', SystemLanguageCode('ja-JP'), 'Japanese, spelled properly');
   CheckEquals('mn', SystemLanguageCode('mn-MN'), 'Mongolian, spelled properly');
   CheckEquals('ru', SystemLanguageCode('ru_RU.UTF-8'), 'a POSIX locale');
   CheckEquals('de', SystemLanguageCode('  DE  '), 'trimmed and case-folded');

   (* Windows says nothing, or says something unrecognisable: '' is what
     the loader reads as the compiled-in English. It must not be a crash
     and it must not be a guess. *)
   CheckEquals('', SystemLanguageCode(''), 'nothing at all');
   CheckEquals('', SystemLanguageCode('   '), 'blank');
   CheckEquals('', SystemLanguageCode('_US'), 'a region with no language');
   CheckEquals('qq', SystemLanguageCode('qq-QQ'),
               'an unknown language is passed through, not invented away');
end;

procedure TUILanguageTests.Test_TheSystemCodeKeepsARegionOnlyWhereACatalogueHasOne;
begin
   BeginTest('the region is kept only where the catalogue is named for one');

   (* WE SHIP pt AND pt_BR, so Brazil must not collapse onto Portugal. *)
   CheckEquals('pt_br', SystemLanguageCode('pt-BR'), 'Brazilian Portuguese');
   CheckEquals('pt', SystemLanguageCode('pt-PT'), 'European Portuguese');
   CheckEquals('pt', SystemLanguageCode('pt'), 'bare Portuguese');

   (* CHINESE IS A SCRIPT QUESTION. The only Chinese catalogue is
     Simplified; Traditional resolves to a code we do not carry, so the
     operator gets English and the log says which code failed -- rather
     than text in the wrong script. *)
   CheckEquals('zh_cn', SystemLanguageCode('zh-Hans-CN'), 'Simplified');
   CheckEquals('zh_cn', SystemLanguageCode('zh-CN'), 'mainland, no script');
   CheckEquals('zh_cn', SystemLanguageCode('zh'), 'bare Chinese is Simplified');
   CheckEquals('zh_tw', SystemLanguageCode('zh-Hant-TW'), 'Traditional');
   CheckEquals('zh_tw', SystemLanguageCode('zh-HK'), 'Hong Kong is Traditional');

   (* EVERY OTHER LANGUAGE DROPS THE REGION, so an Austrian gets German
     rather than a 'de_at' this tree has never had. *)
   CheckEquals('de', SystemLanguageCode('de-AT'), 'Austria reads German');
   CheckEquals('es', SystemLanguageCode('es-MX'), 'Mexico reads Spanish');
end;

procedure TUILanguageTests.Test_EverySystemCodeNamesACatalogueThatShips;
const
   LOCALES: array[0..6] of string = ('ja-JP', 'jp', 'mn-MN', 'mo',
                                     'zh-Hans-CN', 'pt-BR', 'de-DE');
var
   i: integer;
begin
   BeginTest('each resolved code names a catalogue this binary carries');

   (* THE MAPPING IS ONLY WORTH ANYTHING IF IT LANDS ON A REAL CATALOGUE.
     IsUILanguageAvailable reads the RCDATA this test binary links -- the
     same resource the app links -- so this fails the day a catalogue is
     renamed or dropped, which is exactly when the mapping stops being
     true. *)
   for i := Low(LOCALES) to High(LOCALES) do
      begin
      CheckTrue(IsUILanguageAvailable(SystemLanguageCode(LOCALES[i])),
                LOCALES[i] + ' resolves to "' +
                SystemLanguageCode(LOCALES[i]) + '", which ships');
      end;

   (* And the negative, so the check above cannot be passing by accident. *)
   CheckFalse(IsUILanguageAvailable(SystemLanguageCode('qq-QQ')),
              'an unknown locale resolves to a code that does not ship');
end;

(* ---------------------------------------------------------------------
  THE EARLY READ, BEFORE THE SETTINGS OBJECT EXISTS.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_TheEarlyReadFindsTheSetting;
var
   path: string;
begin
   BeginTest('StartupUILanguage reads settings.Display.Language from the file');
   path := TempSettingsFile;
   try
      WriteText(path, '{"settings":{"Display":{"Language":"de"},' +
                      '"Log":{"DebugLevel":"llInfo"}}}');
      CheckEquals('de', StartupUILanguage(path), 'the stored code');
   finally
      RemoveSettingsFile(path);
   end;
end;

procedure TUILanguageTests.Test_TheEarlyReadWithNoSettingIsEmpty;
var
   path: string;
begin
   BeginTest('no Display section, or no settings section: follow the OS');
   path := TempSettingsFile;
   try
      WriteText(path, '{"settings":{"Log":{"DebugLevel":"llInfo"}}}');
      CheckEquals('', StartupUILanguage(path), 'a file from before the setting');

      WriteText(path, '{"general":{}}');
      CheckEquals('', StartupUILanguage(path), 'no settings section at all');

      WriteText(path, '{"settings":{"Display":{"Language":""}}}');
      CheckEquals('', StartupUILanguage(path), '"System default" as stored');
   finally
      RemoveSettingsFile(path);
   end;

   CheckEquals('', StartupUILanguage(path), 'no file at all -- a first run');
end;

procedure TUILanguageTests.Test_ABlankOrBrokenFileFallsThrough;
var
   path: string;
begin
   BeginTest('a blank or unparseable tr4w.json falls through, and does not raise');
   path := TempSettingsFile;
   try
      WriteText(path, '');
      CheckEquals('', StartupUILanguage(path), 'a zero-byte file');

      WriteText(path, '{"settings": {"Display": ');
      CheckEquals('', StartupUILanguage(path), 'a truncated file');

      WriteText(path, '[1, 2, 3]');
      CheckEquals('', StartupUILanguage(path), 'JSON, but not an object');

      WriteText(path, '{"settings":{"Display":"de"}}');
      CheckEquals('', StartupUILanguage(path), 'a group that is not an object');
   finally
      RemoveSettingsFile(path);
   end;
end;

(* ---------------------------------------------------------------------
  THE SETTING ITSELF.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_TheSettingRoundTripsThroughJSON;
var
   a, b: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('Display.Language round-trips through the settings JSON');
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      CheckEquals('', a.Display.Language, 'the default follows the OS');
      a.Display.Language := 'de';
      obj := a.ToJSON;
      try
         CheckEquals('de', obj.FindPath('Display.Language').AsString,
                     'written where StartupUILanguage looks for it');
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals('de', b.Display.Language, 'and read back');
      CheckFalse(a.CommandIsContestScoped('DISPLAY LANGUAGE'),
                 'the station''s, not the contest''s -- it lives in tr4w.json');
   finally
      b.Free;
      a.Free;
   end;
end;

procedure TUILanguageTests.Test_TheCommandAcceptsOnlyWhatShips;
var
   s: TR4WSettings;
   v: string;
begin
   BeginTest('DISPLAY LANGUAGE accepts a shipped code or "", and refuses others');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.OwnsCommand('DISPLAY LANGUAGE'), 'the derived name resolves');
      CheckTrue(s.TrySetByCommand('DISPLAY LANGUAGE', 'de'), 'a shipped code');
      CheckTrue(s.TryGetByCommand('DISPLAY LANGUAGE', v), 'reads back');
      CheckEquals('de', v, 'as set');
      CheckFalse(s.TrySetByCommand('DISPLAY LANGUAGE', 'xx'),
                 'a code no catalogue answers to is refused');
      CheckEquals('de', s.Display.Language, 'and the refusal changes nothing');
      CheckTrue(s.TrySetByCommand('DISPLAY LANGUAGE', ''),
                '"" -- System default -- is a legal value');
      CheckEquals('', s.Display.Language, 'and clears it');
   finally
      s.Free;
   end;
end;

(* ---------------------------------------------------------------------
  WHAT PREFERENCES OFFERS.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_TheListComesFromTheEmbeddedCatalogues;
var
   codes: string;
   offered: TArray<string>;
   i, n: integer;
begin
   BeginTest('the Language list is the catalogues this binary carries');
   codes := ' ' + AvailableLanguages + ' ';
   CheckTrue(Pos(' en ', codes) > 0, 'English is offered: ' + codes);
   CheckTrue(Pos(' de ', codes) > 0, 'and at least one other language');

   CheckTrue(IsUILanguageAvailable('de'), 'de is loadable');
   CheckTrue(IsUILanguageAvailable('EN'), 'en always is, in any case');
   CheckFalse(IsUILanguageAvailable('xx'), 'xx is not');
   CheckFalse(IsUILanguageAvailable(''), '"" is not a language');

   offered := Settings.AllowedValuesForCommand('DISPLAY LANGUAGE');
   CheckTrue(Length(offered) > 2, 'Preferences offers a list, not a text box');
   CheckEquals('', offered[0], 'System default comes first');

   (* EVERY OFFERED CODE IS LOADABLE, and every embedded one is offered: the
     list is the enumeration, so the two cannot disagree. *)
   n := 0;
   for i := 1 to High(offered) do
      begin
      CheckTrue(IsUILanguageAvailable(offered[i]),
                offered[i] + ' is offered and loadable');
      CheckTrue(Pos(' ' + offered[i] + ' ', codes) > 0,
                offered[i] + ' is an available language');
      Inc(n);
      end;
   CheckEquals(Length(Trim(codes)) - Length(StringReplace(Trim(codes), ' ', '',
               [rfReplaceAll])) + 1, n, 'one entry per embedded catalogue');
end;

procedure TUILanguageTests.Test_EachLanguageIsShownInItsOwnName;
const
   (* Measured, all catalogues read for the first time: about 220 ms, and about
     1800 ms in the checked build, where heaptrc records every block of the
     parse. The limit is the same one, times that 8. *)
   {$IFDEF TR4W_CHECKED}
   LIMIT_MS = 8000;
   {$ELSE}
   LIMIT_MS = 1000;
   {$ENDIF}
var
   s: TSettingBase;
   started: TDateTime;
   offered: TArray<string>;
   i: integer;
   elapsed: int64;
   english, own: string;
begin
   BeginTest('each language is offered in its own name, with its code');
   DeclareAllSettings;
   s := FindSetting('appearance.language');
   CheckTrue(s <> nil, 'Preferences has the setting');
   if s = nil then
      begin
      Exit;
      end;
   CheckTrue(s.NeedsRestart, 'and says a restart is needed -- which it is');

   CheckEquals('Deutsch (de)', s.CaptionForValue('de'),
               'German, as its catalogue names itself');
   CheckEquals('English (en)', s.CaptionForValue('en'), 'English');
   (* ...AND NOT FROM A CATALOGUE. English is the compiled-in language and
     has none since 2026-10-21; its name is COMPILED_IN_LANGUAGE_NAME. *)
   CheckFalse(EmbeddedCatalogueEntry('en', 'utr4wstrings.tc_translation_language',
                                     english, own),
              'no English catalogue is embedded');
   CheckEquals('System default', s.CaptionForValue(''),
               'the empty value, in words');
   CheckEquals('xx', UILanguageCaption('xx'),
               'a code with no catalogue shows as the code');

   (* COSTED: the first call parses every catalogue once and the rest are
     cached. Preferences shows the whole list, so this is its price. *)
   offered := Settings.AllowedValuesForCommand('DISPLAY LANGUAGE');
   started := Now;
   for i := 0 to High(offered) do
      begin
      CheckTrue(UILanguageCaption(offered[i]) <> '',
                'a caption for "' + offered[i] + '"');
      end;
   elapsed := MilliSecondsBetween(Now, started);
   CheckTrue(elapsed < LIMIT_MS, Format('all %d captions in %d ms',
                                        [Length(offered), elapsed]));
end;

(* ---------------------------------------------------------------------
  THE ABOUT BOX'S TRANSLATOR CREDIT.

  A catalogue seeded by copying the English kept TC_TRANSLATION_AUTHOR's
  msgid as its msgstr, so the About box said "Dansk oversaettelse af N4AF"
  for a machine translation -- five catalogues did, until 2026-10-16 (NY4I).
  An author that IS the English author is never a translator's credit: a
  real one names the translator, and a machine one names nobody (the About
  box then says LibreTranslate). English itself is exempt -- it is the
  source, and has no catalogue, so it is never credited.

  Reads the EMBEDDED copies, so it checks what ships rather than what is on
  disk.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_NoCatalogueCreditsTheEnglishAuthor;
var
   codes: TStringList;
   english, credit: string;
   i, checked: integer;
begin
   BeginTest('no catalogue credits the English author as its translator');
   codes := TStringList.Create;
   try
      codes.Delimiter := ' ';
      codes.StrictDelimiter := True;
      codes.DelimitedText := AvailableLanguages;
      checked := 0;
      for i := 0 to codes.Count - 1 do
         begin
         if (codes[i] = '') or (codes[i] = 'en') then
            begin
            Continue;
            end;
         if EmbeddedCatalogueEntry(codes[i], TRANSLATION_AUTHOR_IDENTIFIER,
                                   english, credit) then
            begin
            Inc(checked);
            CheckTrue(Trim(credit) <> Trim(english),
                      codes[i] + ' credits "' + credit + '", which is the ' +
                      'English msgid -- a copied author, not a translator. ' +
                      'Name the translator, or leave it empty for a machine ' +
                      'translation');
            end;
         end;
      (* NOT ALLOWED TO PASS BY CHECKING NOTHING. Human-translated catalogues
        (de, es, ...) always carry a credit, so finding none means the lookup
        broke -- an identifier rename, or a .res without the catalogues. *)
      CheckTrue(checked >= 5, Format('%d catalogue credits were checked', [checked]));
      CheckTrue(EmbeddedCatalogueEntry('de', TRANSLATION_AUTHOR_IDENTIFIER,
                                       english, credit),
                'the German catalogue carries its translator credit');
   finally
      codes.Free;
   end;
end;

(* ---------------------------------------------------------------------
  EVERY IDENTIFIER REACHES THE EMBEDDED CATALOGUE, AND THE RIGHT TWIN WINS.

  Make-LanguageRes used to lose keys three ways, all silently, and all of
  them because of how LazUtils reads a .po (translations.pas, ReadPOText):
  a `#:` line is the identifier WHOLE, every `#:` line overwrites the last,
  and a later entry with the same identifier replaces the earlier one.

    * It dropped any `#:` line ending in a line number, identifier and all.
    * It passed a block naming a form property AND a resourcestring through
      as one entry, so only the last `#:` survived.
    * A stale fuzzy copy, appended by a merge, shadowed the reviewed entry.

  Measured 2026-10-16 against tr4w_laz.pot's keys: 358 shadowed and 20
  lost across the catalogues, 202 of them Polish entries whose
  codepage-damaged copy shipped over the reviewed text. Polish showed
  "POLISH" for its own name.

  Each row below exercises one of those cases, through the same identifier
  lookup the program uses. Every row must FIND its entry, so this cannot
  pass by checking nothing.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_EveryIdentifierReachesTheEmbeddedCatalogue;

   procedure Expect(const aCode, aIdentifier, aWant, aWhy: string);
   var
      english, got: string;
   begin
      CheckTrue(EmbeddedCatalogueEntry(aCode, aIdentifier, english, got),
                aCode + ' ' + aIdentifier + ' is in the embedded catalogue -- ' + aWhy);
      CheckEquals(aWant, got, aCode + ' ' + aIdentifier + ' -- ' + aWhy);
   end;

var
   english, got: string;
begin
   BeginTest('every identifier reaches the embedded catalogue, and the reviewed twin wins');

   (* Its key sits on a line ending in a line number, and a fuzzy twin
     ("POLISH") claims the same key later in the file. *)
   Expect('pl', 'utr4wstrings.tc_translation_language', 'Polski',
          'a key sharing its line with a source reference, shadowed by a fuzzy twin');

   (* Keyed on a mixed line as well as on its own line. *)
   Expect('es', TRANSLATION_AUTHOR_IDENTIFIER, 'Jose L. Rami EB2CYQ',
          'the reviewed Spanish credit');
   Expect('uk', TRANSLATION_AUTHOR_IDENTIFIER, 'Valery I. Smiyan UR7QM (SK)',
          'the reviewed Ukrainian credit');

   (* ONE ENTRY, TWO KEYS: the form property and the resourcestring the
     helper assigns. Only the last `#:` used to survive, so the FORM key
     was lost. The text is not pinned (it is a translator's to change),
     only that the key resolves to a translation. *)
   CheckTrue(EmbeddedCatalogueEntry('de', 'tradioeditform.tabnetwork.caption',
                                    english, got),
             'de: the form key of a two-key entry is in the embedded catalogue');
   CheckTrue((got <> '') and (got <> english),
             'de tradioeditform.tabnetwork.caption carries a translation, not "' +
             got + '"');
   CheckTrue(EmbeddedCatalogueEntry('de', 'utr4wstrings.rc_network',
                                    english, got),
             'de: and the resourcestring key of the same entry');
end;

(* ---------------------------------------------------------------------
  A LINE BREAK SURVIVES THE EMBEDDED CATALOGUE.

  Nine TC_ strings break their line with #13, which pas2po wrote into
  the catalogues as the C escape \r. LazUtils' .po reader does not know
  that escape: UTF8CStringToUTF8String (lazutf8.pas:1044) decodes only
  \t \n \" and \\, and for anything else DROPS THE BACKSLASH AND KEEPS THE
  LETTER. So "willst\rund" reached the screen as "willstrund", in every
  language, msgid included -- and an entry with an empty msgstr falls back
  to that damaged msgid (TPOFile.Translate), so the English broke too.

  Make-LanguageRes now rewrites \r (and \r\n) as \n in the SHIPPED copy;
  the .po files keep their \r. This test reads the embedded copies, so it
  checks what ships.

  The set is the nine TC_ strings, named, plus every other resourcestring
  this binary links whose compiled English holds a #13, enumerated from the
  RTL's own resource string tables -- the sLineBreak strings of uAppStrings
  among them, whose catalogue escape is \n and always worked.

  Two assertions per (language, identifier):

    * THE LOST-ESCAPE PATTERN, asked of the msgid. LazUtils decodes the
      msgid and the msgstr with the same routine, so a msgid that matches
      the compiled English -- every break where the English has one --
      proves the escapes were decoded. A lost one leaves the letter r where
      the English has a break.
    * A NON-EMPTY TRANSLATION HOLDS A LINE BREAK. #10 or #13: on Windows
      LazUtils turns \n into CRLF, elsewhere into LF.

  Line endings are compared as breaks, not bytes: CR, LF, CRLF and LFCR
  each count as one, as po_lint counts them.
  --------------------------------------------------------------------- *)

(* SetResourceStrings' iterator. Value is the DEFAULT value -- the compiled
  English -- and returning '' leaves the current value as it is, so the walk
  changes nothing. *)
function CollectBrokenLines(Name, Value: AnsiString; Hash: Longint;
                            arg: pointer): AnsiString;
begin
   Result := '';
   if Pos(#13, Value) > 0 then
      begin
      TStringList(arg).Values[LowerCase(string(Name))] := UTF8Decode(Value);
      end;
end;

(* Every CR, LF, CRLF or LFCR becomes one #10, read left to right. *)
function NormalisedBreaks(const s: string): string;
var
   i: integer;
begin
   Result := '';
   i := 1;
   while i <= Length(s) do
      begin
      if (s[i] = #13) or (s[i] = #10) then
         begin
         if (i < Length(s))                   and
            ((s[i + 1] = #13) or (s[i + 1] = #10)) and
            (s[i + 1] <> s[i]) then
            begin
            Inc(i);
            end;
         Result := Result + #10;
         end
      else
         begin
         Result := Result + s[i];
         end;
      Inc(i);
      end;
end;

procedure TUILanguageTests.Test_ALineBreakSurvivesTheEmbeddedCatalogue;
const
   (* REVIEWED TRANSLATIONS WRITTEN ON ONE LINE (measured 2026-11-03). The
     translator dropped the break; that is a reading for a native speaker,
     not a defect of the generator, and the .po is not edited here. po_lint
     reports each as CONTROL CHARS differ. AN EXEMPTION THAT NO LONGER
     APPLIES FAILS: if the translation gains a break, delete its row. *)
   ONE_LINE: array[0..2] of string = (
      'es utr4wstrings.tc_therewerecalls',
      'ru utr4wstrings.tc_enteryourprecedencechecksection',
      'uk utr4wstrings.tc_enteryourprecedencechecksection');
var
   wanted, codes, exempt, seen: TStringList;
   english, compiled, translation, ident, pair, why: string;
   c, i, found, translated, named: integer;
   hasBreak: boolean;
begin
   BeginTest('a #13 line break reaches the screen in every embedded language');
   wanted := TStringList.Create;
   codes := TStringList.Create;
   exempt := TStringList.Create;
   seen := TStringList.Create;
   try
      (* THE NINE TC_ STRINGS ARE NAMED, NOT ONLY ENUMERATED. The RTL's
        table holds only the resourcestrings this binary LINKS -- smart
        linking drops the rest -- and five of the then ten were referenced
        by nothing the test binary used (measured 2026-11-03: the walk found
        five of the then eleven; the eleventh, TC_DIFVERSION, was dead and
        was deleted, so it was not one the walk found). The tenth,
        TC_FOLDERALREADYEXISTSOVERWRITE, was retired with its false
        "Overwrite ?" question (issue 276). Naming them here links them, so
        all nine are checked. *)
      wanted.Values['utr4wstrings.tc_newenglandstateabreviation']       := TC_NEWENGLANDSTATEABREVIATION;
      wanted.Values['utr4wstrings.tc_enteryourgeographicalcoordinates'] := TC_ENTERYOURGEOGRAPHICALCOORDINATES;
      wanted.Values['utr4wstrings.tc_enteryourprecedencechecksection']  := TC_ENTERYOURPRECEDENCECHECKSECTION;
      wanted.Values['utr4wstrings.tc_enteryourqthandthename']           := TC_ENTERYOURQTHANDTHENAME;
      wanted.Values['utr4wstrings.tc_therewerecalls']                   := TC_THEREWERECALLS;
      wanted.Values['utr4wstrings.tc_invalidstatementin']               := TC_INVALIDSTATEMENTIN;
      wanted.Values['utr4wstrings.tc_unabletofindctydat']               := TC_UNABLETOFINDCTYDAT;
      wanted.Values['utr4wstrings.tc_invalidstatementinconfigfile']     := TC_INVALIDSTATEMENTINCONFIGFILE;
      wanted.Values['utr4wstrings.tc_alreadyexistsokaytodelete']        := TC_ALREADYEXISTSOKAYTODELETE;
      named := wanted.Count;
      (* And everything else this binary links whose English holds a #13 --
        the sLineBreak strings of uAppStrings among them. The walk passes
        the DEFAULT value, so it also replaces the named values above with
        the compiled English, should any test have loaded a catalogue. *)
      SetResourceStrings(CollectBrokenLines, wanted);
      for i := 0 to named - 1 do
         begin
         CheckTrue(Pos(#13, wanted.ValueFromIndex[i]) > 0,
                   wanted.Names[i] + ' breaks its line with #13 in the compiled English');
         end;
      for i := Low(ONE_LINE) to High(ONE_LINE) do
         begin
         exempt.Add(ONE_LINE[i]);
         end;
      codes.Delimiter := ' ';
      codes.StrictDelimiter := True;
      codes.DelimitedText := AvailableLanguages;
      found := 0;
      translated := 0;
      for c := 0 to codes.Count - 1 do
         begin
         if (codes[c] = '') or (codes[c] = COMPILED_IN_LANGUAGE) then
            begin
            Continue;
            end;
         for i := 0 to wanted.Count - 1 do
            begin
            ident := wanted.Names[i];
            compiled := wanted.ValueFromIndex[i];
            if not EmbeddedCatalogueEntry(codes[c], ident, english, translation) then
               begin
               Continue;   (* an LCL string, or one this catalogue lacks *)
               end;
            Inc(found);
            pair := codes[c] + ' ' + ident;

            why := '';
            if NormalisedBreaks(english) <> NormalisedBreaks(compiled) then
               begin
               if NormalisedBreaks(english) =
                  StringReplace(NormalisedBreaks(compiled), #10, 'r', [rfReplaceAll]) then
                  begin
                  why := 'the \r escape was LOST -- LazUtils kept the letter r ' +
                         '(lazutf8.pas:1044); Make-LanguageRes must rewrite it as \n';
                  end
               else
                  begin
                  why := 'the embedded msgid is not the compiled English';
                  end;
               end;
            CheckTrue(why = '', pair + ': ' + why + ' -- msgid "' + english + '"');

            if translation = '' then
               begin
               Continue;
               end;
            Inc(translated);
            hasBreak := (Pos(#10, translation) > 0) or (Pos(#13, translation) > 0);
            if exempt.IndexOf(pair) >= 0 then
               begin
               seen.Add(pair);
               CheckFalse(hasBreak, pair + ' now carries a line break: remove ' +
                          'its ONE_LINE exemption');
               end
            else
               begin
               CheckTrue(hasBreak, pair + ' has no line break in "' + translation + '"');
               end;
            end;
         end;

      (* NOT ALLOWED TO PASS BY CHECKING NOTHING: nine TC_ strings carry
        #13 and 21 catalogues translate them. *)
      CheckTrue(wanted.Count > named,
                Format('the resource string walk added %d strings to the %d named',
                       [wanted.Count - named, named]));
      CheckTrue(found >= 100, Format('%d embedded entries were checked', [found]));
      CheckTrue(translated >= 100, Format('%d translations were checked', [translated]));
      for i := 0 to exempt.Count - 1 do
         begin
         CheckTrue(seen.IndexOf(exempt[i]) >= 0,
                   exempt[i] + ' no longer ships a one-line translation to ' +
                   'exempt: remove its ONE_LINE row');
         end;
   finally
      seen.Free;
      exempt.Free;
      codes.Free;
      wanted.Free;
   end;
end;

(* ---------------------------------------------------------------------
  A LOOSE CATALOGUE IS REPORTED (2026-11-24).

  languages\<lang>\tr4w.po in the data directory overrides the embedded
  catalogue. Twenty-one forgotten test copies did that for three months with
  one Info line as the only trace, so the loader now records the file and its
  date and the program shows a notice. LoadEmbeddedTranslation itself is not
  called here: it rewrites the resource-string table and installs the form
  translator for every later test in this binary.
  --------------------------------------------------------------------- *)

procedure TUILanguageTests.Test_ALooseCatalogueIsNamedWithItsDate;
const
   SAMPLE_FILE = 'C:\TR4W\languages\de\tr4w.po';
var
   text: string;
{$IFDEF WINDOWS}
   dated: TDateTime;
   savedDir, scratch, found: string;
{$ENDIF}
begin
   BeginTest('a loose catalogue is named, with its date, and nothing else is');

   (* This binary loads no catalogue, so nothing is reported. *)
   CheckEquals('', ActiveCatalogueFile, 'no loose file is in force');
   CheckEquals('', LooseCatalogueNotice, 'so there is no notice');
   CheckEquals('', LooseCatalogueNoticeText('', EncodeDate(2026, 8, 28)),
               'no file, no notice -- whatever the date');

   text := LooseCatalogueNoticeText(SAMPLE_FILE, EncodeDate(2026, 8, 28));
   CheckTrue(Pos(SAMPLE_FILE, text) > 0, 'the notice names the file: ' + text);
   CheckTrue(Pos('2026-08-28', text) > 0, 'and its date: ' + text);
   CheckTrue(Pos(SAMPLE_FILE, text) < Pos('2026-08-28', text),
             'the file first, then the date -- the order the specifiers say');

{$IFDEF WINDOWS}
   (* THE PROBE THE LOADER USES. On Windows the data directory is the
     working directory (uAppPaths.AppDir), so a scratch directory stands in
     for tr4w\target. Off Windows it is not, and this half is skipped. *)
   savedDir := GetCurrentDir;
   scratch := IncludeTrailingPathDelimiter(GetTempDir) +
              Format('tr4w-loosepo-%d', [Random(1000000000)]);
   ForceDirectories(scratch + '\languages\xx');
   try
      SetCurrentDir(scratch);
      found := LooseCatalogueFile('yy', dated);
      CheckEquals('', found, 'no file for a language with none');
      CheckTrue(dated = 0, 'and no date');

      WriteText(scratch + '\languages\xx\tr4w.po', 'msgid ""' + LineEnding +
                'msgstr ""' + LineEnding);
      found := LooseCatalogueFile('xx', dated);
      CheckTrue(SameText(ExpandFileName(found),
                         ExpandFileName(scratch + '\languages\xx\tr4w.po')),
                'the file in the data directory is found: ' + found);
      CheckTrue(dated > EncodeDate(2026, 1, 1), 'with its date');
   finally
      SetCurrentDir(savedDir);
      DeleteFile(scratch + '\languages\xx\tr4w.po');
      RemoveDir(scratch + '\languages\xx');
      RemoveDir(scratch + '\languages');
      RemoveDir(scratch);
   end;
{$ENDIF}
end;

procedure TUILanguageTests.RunAllTests;
begin
   Randomize;
   Test_TheSwitchBeatsTheSetting;
   Test_TheSettingBeatsTheSystem;
   Test_AnEmptySettingFollowsTheSystem;
   Test_NothingAtAllIsEnglish;
   Test_AnUnknownSettingFallsBackAndSaysSo;
   Test_TheSettingIsCaseFolded;
   Test_LanguagePartOfALocale;
   Test_TheSystemCodeRepairsTheWindowsSpellings;
   Test_TheSystemCodeKeepsARegionOnlyWhereACatalogueHasOne;
   Test_EverySystemCodeNamesACatalogueThatShips;
   Test_TheEarlyReadFindsTheSetting;
   Test_TheEarlyReadWithNoSettingIsEmpty;
   Test_ABlankOrBrokenFileFallsThrough;
   Test_TheSettingRoundTripsThroughJSON;
   Test_TheCommandAcceptsOnlyWhatShips;
   Test_TheListComesFromTheEmbeddedCatalogues;
   Test_EachLanguageIsShownInItsOwnName;
   Test_NoCatalogueCreditsTheEnglishAuthor;
   Test_EveryIdentifierReachesTheEmbeddedCatalogue;
   Test_ALineBreakSurvivesTheEmbeddedCatalogue;
   Test_ALooseCatalogueIsNamedWithItsDate;
end;

end.
