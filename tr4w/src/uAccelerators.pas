unit uAccelerators;
{$I tr4w.inc}
{
  THE KEYBOARD BINDINGS, AS DATA, IN ONE PLACE.

  A command's keystroke used to be stated TWICE, with nothing keeping the two in
  step:

    * the 'T' ACCELERATORS resource inside tr4w_eng.RES, loaded with
      LoadAccelerators and applied by TranslateAccelerator -- what actually
      fires;
    * a caption constant in uMenu.pas (RC_EXIT_HK = #9'Alt+X') concatenated onto
      the menu text -- what the operator READS.

  Worse, there were ELEVEN accelerator tables, one per language .RES, and they
  had drifted from each other. Measured 2026-08-17 and written up in
  docs\ACCELERATOR_AUDIT.md:

    * Ctrl+T (POTA repeat) existed in English ONLY;
    * Alt+- (toggle autosend) was bound in ger and ukr and nowhere else, which
      is why the English menu advertised a keystroke that did nothing;
    * commit 344ddea9, "update Alt+O accelerator ID to 10603 in ALL language
      files", reached eight of the eleven.

  One Pascal table makes that class of drift impossible rather than merely
  unlikely, and it is a PREREQUISITE for the LCL migration: TranslateAccelerator
  is Win32 and dies with the message loop, so TMenuItem.ShortCut has to be
  carrying every binding before the loop goes.

  SEEDED FROM THE BINARY, NOT FROM THE CAPTIONS. The rows below were generated
  by test\ui\Dump-Accelerators.ps1 reading the live table out of tr4w.exe. That
  matters: 25 of the 97 bindings are displayed by NO menu row, so transcribing
  the _HK constants would have silently dropped a quarter of the keyboard --
  Ctrl+Alt+B Cabrillo, Ctrl+W WinKeyer, Alt+0..Alt+9 time increment, Ctrl+O
  missing-mults, Ctrl+T POTA, and Enter (id 10651, which has no menu_ constant
  at all). And the captions were the very thing under suspicion, so they could
  not also be the oracle.

  ONE DELIBERATE CHANGE from what the binary said (NY4I, 2026-08-17: "menu alt p
  should be alt-p"): Alt+P moves from 10101 menu_messages to 10317 menu_alt_p,
  whose caption had claimed it all along. 10101 gives it up -- two commands
  cannot answer one keystroke. 10317 keeps Ctrl+Alt+W as well; nobody asked for
  that to be removed and a second accelerator for one command is legal.

  A KEYSTROKE CAN BE DEFINED IN A THIRD PLACE -- A CONTROL'S OWN KEY HANDLER --
  AND THAT IS WHY 10503/10504 ARE ROWS HERE AT ALL. PgUp and PgDn (CW speed
  up/down) were bound by uMainWindowProc.TTR4WEntryEvents.EntryKeyDown and by
  nothing that reads the .RES, so a tool that dumps the accelerator table could
  not see them. Recording them was what made them visible.

  THEY ARE MENU ITEM SHORTCUTS NOW (NY4I, 2026-09-26) and that entry-field arm
  is DELETED, so the third place is empty again. The difference mattered and is
  the behaviour change: the entry field's handler fired ONLY while a call or
  exchange field had focus, while a TMenuItem.ShortCut fires from any modeless
  form. uEditingKeys is what keeps a focused grid, list box or memo scrolling.

  THIS NOTE SAID "the MESSAGE LOOP at tr4w.lpr:1589-1590" UNTIL 2026-09-26, and
  that loop no longer exists (tr4w.lpr is 585 lines and runs Application.Run).
}

interface

uses
  LCLType,
  uTR4WStrings;

type
  { One binding. acDisplay is what the menu shows, so the keystroke and the text
    that advertises it can no longer disagree -- that is the whole point. }
  TAcceleratorRow = record
    acId:      Word;
    acCtrl:    boolean;
    acAlt:     boolean;
    acShift:   boolean;
    acKey:     Word;     // a virtual-key code; every row is FVIRTKEY
    acDisplay: string;
    (* False = THE INPUT HOOK DOES NOT INSTALL THIS KEYSTROKE. Two shapes now,
      both real -- see docs\ACCELERATOR_AUDIT.md:

        * another id already answers the key -- Alt+X is bound to 10002
          menu_exit, and 10337 menu_alt_x runs the same ExitProgram(True), so
          showing Alt+X on both is truthful;
        * NOTHING binds it -- 10320 Alt+-, advertised and dead for years.

      A THIRD SHAPE IS GONE (2026-09-26): "a control's own key handler binds
      it", which was PgUp and PgDn in
      uMainWindowProc.TTR4WEntryEvents.EntryKeyDown. That arm is deleted and the
      menu item owns those keystrokes, so no row is bound outside this table and
      the menu.

      ALL FOUR acInstall:false ROWS ARE MENU SHORTCUTS NOW (NY4I, 2026-09-26):
      they are named in uMenu's DISPLAY_ONLY_ROWS_A_MENU_ITEM_MAY_BIND, which is
      a LIST -- four ids with a reason each -- and not a relaxation of this flag.
      So acInstall False does not mean "bound by nothing here"; it means "not
      installed by uAppInputHooks", and whether a menu item binds it is uMenu's
      question. It stays False for exactly that reason: were it True the hook
      would install the key as well, and the keystroke would have two owners. *)
    acInstall: boolean;
  end;

const
  (* macOS carries four more rows: the Control+arrow CW speed keys. *)
  ACCELERATOR_LAST = {$IFDEF DARWIN}99{$ELSE}95{$ENDIF};

  ACCELERATORS: array[0..ACCELERATOR_LAST] of TAcceleratorRow = (
    (acId: 10002; acCtrl: false; acAlt: true ; acShift: false; acKey: $58; acDisplay: 'Alt+X'; acInstall: true),   // menu_exit
    (acId: 10003; acCtrl: true ; acAlt: true ; acShift: false; acKey: $42; acDisplay: 'Ctrl+Alt+B'; acInstall: true),   // menu_cabrillo
    (acId: 10100; acCtrl: true ; acAlt: false; acShift: false; acKey: $4A; acDisplay: 'Ctrl+J'; acInstall: true),   // menu_options
    (* The settings of Radio 1 and of Radio 2, as in 4.x (issue 599). *)
    (acId: 10103; acCtrl: true ; acAlt: true ; acShift: false; acKey: $31; acDisplay: 'Ctrl+Alt+1'; acInstall: true),   // menu_cat_radio_one
    (acId: 10106; acCtrl: true ; acAlt: true ; acShift: false; acKey: $32; acDisplay: 'Ctrl+Alt+2'; acInstall: true),   // menu_cat_radio_two
    (acId: 10107; acCtrl: true ; acAlt: false; acShift: false; acKey: $57; acDisplay: 'Ctrl+W'; acInstall: true),   // menu_winkeyer2
    (acId: 10200; acCtrl: true ; acAlt: false; acShift: true ; acKey: $C0; acDisplay: 'Ctrl+Shift+`'; acInstall: true),   // menu_windows_bandmap
    (acId: 10201; acCtrl: true ; acAlt: false; acShift: true ; acKey: $31; acDisplay: 'Ctrl+Shift+1'; acInstall: true),   // menu_windows_dupesheet1
    (acId: 10202; acCtrl: true ; acAlt: false; acShift: true ; acKey: $32; acDisplay: 'Ctrl+Shift+2'; acInstall: true),   // menu_windows_funckeys
    (acId: 10203; acCtrl: true ; acAlt: false; acShift: true ; acKey: $33; acDisplay: 'Ctrl+Shift+3'; acInstall: true),   // menu_windows_trmasterdta
    (acId: 10204; acCtrl: true ; acAlt: false; acShift: true ; acKey: $34; acDisplay: 'Ctrl+Shift+4'; acInstall: true),   // menu_windows_remmults
    (acId: 10205; acCtrl: true ; acAlt: false; acShift: true ; acKey: $35; acDisplay: 'Ctrl+Shift+5'; acInstall: true),   // menu_windows_radiointerface1
    (acId: 10206; acCtrl: true ; acAlt: false; acShift: true ; acKey: $36; acDisplay: 'Ctrl+Shift+6'; acInstall: true),   // menu_windows_radiointerface2
    (acId: 10210; acCtrl: true ; acAlt: false; acShift: true ; acKey: $37; acDisplay: 'Ctrl+Shift+7'; acInstall: true),   // menu_windows_intercom
    (acId: 10211; acCtrl: true ; acAlt: false; acShift: true ; acKey: $38; acDisplay: 'Ctrl+Shift+8'; acInstall: true),   // menu_windows_getscores
    (acId: 10212; acCtrl: true ; acAlt: false; acShift: true ; acKey: $39; acDisplay: 'Ctrl+Shift+9'; acInstall: true),   // menu_windows_stations
    (* Ctrl+Shift+0 went with the MP3 recorder window, 2026-09-07. *)
    (acId: 10300; acCtrl: false; acAlt: true ; acShift: false; acKey: $41; acDisplay: 'Alt+A'; acInstall: true),   // menu_alt_wkmode
    (acId: 10301; acCtrl: false; acAlt: true ; acShift: false; acKey: $43; acDisplay: 'Alt+C'; acInstall: true),   // menu_alt_autocqresume
    (acId: 10302; acCtrl: false; acAlt: true ; acShift: false; acKey: $44; acDisplay: 'Alt+D'; acInstall: true),   // menu_alt_dupecheck
    (acId: 10303; acCtrl: false; acAlt: true ; acShift: false; acKey: $45; acDisplay: 'Alt+E'; acInstall: true),   // menu_alt_SO2R_edit
    (acId: 10304; acCtrl: false; acAlt: true ; acShift: false; acKey: $46; acDisplay: 'Alt+F'; acInstall: true),   // menu_alt_savetofloppy
    (acId: 10305; acCtrl: false; acAlt: true ; acShift: false; acKey: $47; acDisplay: 'Alt+G'; acInstall: true),   // menu_alt_swapmults
    (acId: 10306; acCtrl: false; acAlt: true ; acShift: false; acKey: $49; acDisplay: 'Alt+I'; acInstall: true),   // menu_alt_incnumber
    (acId: 10307; acCtrl: false; acAlt: true ; acShift: false; acKey: $4A; acDisplay: 'Alt+J'; acInstall: true),   // menu_alt_multbell
    (acId: 10308; acCtrl: false; acAlt: true ; acShift: false; acKey: $4B; acDisplay: 'Alt+K'; acInstall: true),   // menu_alt_killcw
    (acId: 10309; acCtrl: false; acAlt: true ; acShift: false; acKey: $4C; acDisplay: 'Alt+L'; acInstall: true),   // menu_alt_searchlog
    (acId: 10310; acCtrl: false; acAlt: true ; acShift: false; acKey: $4E; acDisplay: 'Alt+N'; acInstall: true),   // menu_alt_transfreq
    (acId: 10312; acCtrl: false; acAlt: true ; acShift: false; acKey: $51; acDisplay: 'Alt+Q'; acInstall: true),   // menu_alt_autocq
    (acId: 10313; acCtrl: false; acAlt: true ; acShift: false; acKey: $52; acDisplay: 'Alt+R'; acInstall: true),   // menu_alt_tooglerigs
    (acId: 10314; acCtrl: false; acAlt: true ; acShift: false; acKey: $53; acDisplay: 'Alt+S'; acInstall: true),   // menu_alt_cwspeed
    (acId: 10315; acCtrl: false; acAlt: true ; acShift: false; acKey: $54; acDisplay: 'Alt+T'; acInstall: true),   // menu_alt_settime
    (acId: 10317; acCtrl: false; acAlt: true ; acShift: false; acKey: $50; acDisplay: 'Alt+P'; acInstall: true),   // menu_alt_p
    (acId: 10317; acCtrl: true ; acAlt: true ; acShift: false; acKey: $57; acDisplay: 'Ctrl+Alt+W'; acInstall: true),   // menu_alt_p
    (acId: 10318; acCtrl: false; acAlt: true ; acShift: false; acKey: $5A; acDisplay: 'Alt+Z'; acInstall: true),   // menu_alt_initialexhange
    (acId: 10319; acCtrl: false; acAlt: true ; acShift: false; acKey: $BB; acDisplay: 'Alt+='; acInstall: true),   // menu_alt_tooglesidetone
    (acId: 10320; acCtrl: false; acAlt: true ; acShift: false; acKey: $BD; acDisplay: 'Alt+-'; acInstall: false),   // menu_alt_toogleautosend -- the MENU ITEM binds it (uMenu, 2026-09-26); the hook does not
    (acId: 10321; acCtrl: false; acAlt: true ; acShift: false; acKey: $42; acDisplay: 'Alt+B'; acInstall: true),   // menu_alt_bandup
    (acId: 10322; acCtrl: false; acAlt: true ; acShift: false; acKey: $56; acDisplay: 'Alt+V'; acInstall: true),   // menu_alt_banddown
    (acId: 10323; acCtrl: false; acAlt: true ; acShift: false; acKey: $4D; acDisplay: 'Alt+M'; acInstall: true),   // menu_alt_ssbcwmode
    (acId: 10324; acCtrl: false; acAlt: true ; acShift: false; acKey: $59; acDisplay: 'Alt+Y'; acInstall: true),   // menu_alt_deleteqso
    (acId: 10325; acCtrl: false; acAlt: true ; acShift: false; acKey: $57; acDisplay: 'Alt+W'; acInstall: true),   // menu_alt_init_qso
    (acId: 10327; acCtrl: false; acAlt: true ; acShift: false; acKey: $31; acDisplay: 'Alt+1'; acInstall: true),   // menu_alt_increment_time_1
    (acId: 10328; acCtrl: false; acAlt: true ; acShift: false; acKey: $32; acDisplay: 'Alt+2'; acInstall: true),   // menu_alt_increment_time_2
    (acId: 10329; acCtrl: false; acAlt: true ; acShift: false; acKey: $33; acDisplay: 'Alt+3'; acInstall: true),   // menu_alt_increment_time_3
    (acId: 10330; acCtrl: false; acAlt: true ; acShift: false; acKey: $34; acDisplay: 'Alt+4'; acInstall: true),   // menu_alt_increment_time_4
    (acId: 10331; acCtrl: false; acAlt: true ; acShift: false; acKey: $35; acDisplay: 'Alt+5'; acInstall: true),   // menu_alt_increment_time_5
    (acId: 10332; acCtrl: false; acAlt: true ; acShift: false; acKey: $36; acDisplay: 'Alt+6'; acInstall: true),   // menu_alt_increment_time_6
    (acId: 10333; acCtrl: false; acAlt: true ; acShift: false; acKey: $37; acDisplay: 'Alt+7'; acInstall: true),   // menu_alt_increment_time_7
    (acId: 10334; acCtrl: false; acAlt: true ; acShift: false; acKey: $38; acDisplay: 'Alt+8'; acInstall: true),   // menu_alt_increment_time_8
    (acId: 10335; acCtrl: false; acAlt: true ; acShift: false; acKey: $39; acDisplay: 'Alt+9'; acInstall: true),   // menu_alt_increment_time_9
    (acId: 10336; acCtrl: false; acAlt: true ; acShift: false; acKey: $30; acDisplay: 'Alt+0'; acInstall: true),   // menu_alt_increment_time_0
    (acId: 10337; acCtrl: false; acAlt: true ; acShift: false; acKey: $58; acDisplay: 'Alt+X'; acInstall: false),   // menu_alt_x -- Alt+X is also bound to 10002, same action; both menu items carry it
    (acId: 10400; acCtrl: true ; acAlt: false; acShift: false; acKey: $41; acDisplay: 'Ctrl+A'; acInstall: true),   // menu_ctrl_sendkeyboardinput
    (acId: 10401; acCtrl: true ; acAlt: false; acShift: false; acKey: $42; acDisplay: 'Ctrl+B'; acInstall: true),   // menu_ctrl_commtopacket
    (acId: 10402; acCtrl: true ; acAlt: false; acShift: false; acKey: $4B; acDisplay: 'Ctrl+K'; acInstall: true),   // menu_ctrl_cleardupesheet
    (acId: 10403; acCtrl: true ; acAlt: false; acShift: false; acKey: $4C; acDisplay: 'Ctrl+L'; acInstall: true),   // menu_ctrl_viewlogdat
    (acId: 10404; acCtrl: true ; acAlt: false; acShift: false; acKey: $4E; acDisplay: 'Ctrl+N'; acInstall: true),   // menu_ctrl_note
    (acId: 10406; acCtrl: true ; acAlt: false; acShift: false; acKey: $50; acDisplay: 'Ctrl+P'; acInstall: true),   // menu_ctrl_redoposscalls
    (acId: 10407; acCtrl: true ; acAlt: false; acShift: false; acKey: $51; acDisplay: 'Ctrl+Q'; acInstall: true),   // menu_ctrl_qtcfunctions
    (acId: 10408; acCtrl: true ; acAlt: false; acShift: false; acKey: $52; acDisplay: 'Ctrl+R'; acInstall: true),   // menu_ctrl_recalllastentry
    (acId: 10409; acCtrl: true ; acAlt: false; acShift: false; acKey: $55; acDisplay: 'Ctrl+U'; acInstall: true),   // menu_ctrl_viewpacketspots
    (acId: 10410; acCtrl: true ; acAlt: false; acShift: false; acKey: $59; acDisplay: 'Ctrl+Y'; acInstall: true),   // menu_ctrl_refreshbandmap
    (acId: 10411; acCtrl: true ; acAlt: false; acShift: false; acKey: $BD; acDisplay: 'Ctrl+-'; acInstall: true),   // menu_ctrl_SplitOff
    (acId: 10413; acCtrl: true ; acAlt: false; acShift: false; acKey: $23; acDisplay: 'Ctrl+End'; acInstall: true),   // menu_ctrl_cursorinbandmap
    (acId: 10414; acCtrl: true ; acAlt: false; acShift: false; acKey: $0D; acDisplay: 'Ctrl+Enter'; acInstall: true),   // menu_ctrl_logqsowithoutcw
    (acId: 10415; acCtrl: true ; acAlt: false; acShift: false; acKey: $2D; acDisplay: 'Ctrl+Ins'; acInstall: true),   // menu_ctrl_PlaceHolder
    (acId: 10416; acCtrl: true ; acAlt: false; acShift: false; acKey: $DD; acDisplay: 'Ctrl+]'; acInstall: true),   // menu_ctrl_ct1bohscreen
    (acId: 10417; acCtrl: true ; acAlt: false; acShift: false; acKey: $24; acDisplay: 'Ctrl+Home'; acInstall: true),   // menu_ctrl_cursorintelnet
    (acId: 10418; acCtrl: true ; acAlt: false; acShift: false; acKey: $49; acDisplay: 'Ctrl+I'; acInstall: true),   // menu_ctrl_incAQSLinterval
    (acId: 10419; acCtrl: true ; acAlt: false; acShift: false; acKey: $44; acDisplay: 'Ctrl+D'; acInstall: true),   // menu_ctrl_decAQSLinterval
    (acId: 10420; acCtrl: true ; acAlt: false; acShift: false; acKey: $32; acDisplay: 'Ctrl+2'; acInstall: true),   // menu_ctrl_showCallsign
    (acId: 10421; acCtrl: true ; acAlt: false; acShift: false; acKey: $33; acDisplay: 'Ctrl+3'; acInstall: true),   // menu_ctrl_showSpeed
    (acId: 10422; acCtrl: true ; acAlt: false; acShift: false; acKey: $34; acDisplay: 'Ctrl+4'; acInstall: true),   // menu_ctrl_showBand
    (acId: 10423; acCtrl: true ; acAlt: false; acShift: false; acKey: $31; acDisplay: 'Ctrl+1'; acInstall: true),   // menu_ctrl_showQSONumber
    (acId: 10424; acCtrl: true ; acAlt: false; acShift: false; acKey: $43; acDisplay: 'Ctrl+C'; acInstall: true),   // menu_ctrl_clearmultsheet
    (acId: 10425; acCtrl: true ; acAlt: false; acShift: false; acKey: $53; acDisplay: 'Ctrl+S'; acInstall: true),   // menu_ctrl_shdxcallsign
    (acId: 10426; acCtrl: true ; acAlt: false; acShift: false; acKey: $56; acDisplay: 'Ctrl+V'; acInstall: true),   // menu_ctrl_execute_config
    (acId: 10428; acCtrl: true ; acAlt: true ; acShift: false; acKey: $50; acDisplay: 'Ctrl+Alt+P'; acInstall: true),   // menu_alt_ctrl_redoposscalls
    (acId: 10500; acCtrl: false; acAlt: false; acShift: false; acKey: $13; acDisplay: 'Pause'; acInstall: true),   // menu_mainwindow_setfocus
    (acId: 10501; acCtrl: false; acAlt: false; acShift: false; acKey: $2D; acDisplay: 'Ins'; acInstall: true),   // menu_insertmode
    (acId: 10502; acCtrl: false; acAlt: false; acShift: false; acKey: $1B; acDisplay: 'Esc'; acInstall: true),   // menu_escape
    (acId: 10503; acCtrl: false; acAlt: false; acShift: false; acKey: $21; acDisplay: 'PgUp'; acInstall: false),   // menu_cwspeedup -- the MENU ITEM binds it
    (acId: 10504; acCtrl: false; acAlt: false; acShift: false; acKey: $22; acDisplay: 'PgDn'; acInstall: false),   // menu_cwspeeddown -- the MENU ITEM binds it
{$IFDEF DARWIN}
    (* macOS ONLY (NY4I, 2026-12-03): Control+Up / Control+Down also change the
      active radio's CW speed, for laptops with no page keys. The FIRST row for
      an id is the menu item's ShortCut, so the menu shows PgUp / PgDn as on
      the other platforms; these are second rows the input hook installs. *)
    (acId: 10503; acCtrl: true ; acAlt: false; acShift: false; acKey: $26; acDisplay: 'Ctrl+Up'; acInstall: true),   // menu_cwspeedup -- second binding, the hook's
    (acId: 10504; acCtrl: true ; acAlt: false; acShift: false; acKey: $28; acDisplay: 'Ctrl+Down'; acInstall: true),   // menu_cwspeeddown -- second binding, the hook's
{$ENDIF}
    (acId: 10505; acCtrl: false; acAlt: false; acShift: true ; acKey: $09; acDisplay: 'Shift+Tab'; acInstall: true),   // menu_cqmode
    (acId: 10506; acCtrl: false; acAlt: false; acShift: false; acKey: $09; acDisplay: 'Tab'; acInstall: true),   // menu_spmode_ortab
    (acId: 10507; acCtrl: false; acAlt: false; acShift: false; acKey: $C0; acDisplay: '`'; acInstall: true),   // menu_ctrl_sendspot
    (acId: 10509; acCtrl: false; acAlt: false; acShift: true ; acKey: $DE; acDisplay: 'Shift+'''; acInstall: true),   // menu_send_message
    (acId: 10510; acCtrl: true ; acAlt: true ; acShift: false; acKey: $53; acDisplay: 'Ctrl+Alt+S'; acInstall: true),   // menu_getserverlog
    (acId: 10513; acCtrl: true ; acAlt: false; acShift: false; acKey: $21; acDisplay: 'Ctrl+PgUp'; acInstall: true),   // menu_inactiveradio_cwspeedup
    (acId: 10514; acCtrl: true ; acAlt: false; acShift: false; acKey: $22; acDisplay: 'Ctrl+PgDn'; acInstall: true),   // menu_inactiveradio_cwspeeddown
{$IFDEF DARWIN}
    (* macOS ONLY: Control+Option+Up / Down also change the inactive radio's CW
      speed. Second rows, so the menu shows Ctrl+PgUp / Ctrl+PgDn. *)
    (acId: 10513; acCtrl: true ; acAlt: true ; acShift: false; acKey: $26; acDisplay: 'Ctrl+Alt+Up'; acInstall: true),   // menu_inactiveradio_cwspeedup
    (acId: 10514; acCtrl: true ; acAlt: true ; acShift: false; acKey: $28; acDisplay: 'Ctrl+Alt+Down'; acInstall: true),   // menu_inactiveradio_cwspeeddown
{$ENDIF}
    (acId: 10517; acCtrl: true ; acAlt: true ; acShift: false; acKey: $49; acDisplay: 'Ctrl+Alt+I'; acInstall: true),   // menu_login
    (* Ctrl+O, "operator" (issue 508): passing the mic is one keystroke each
      way. Free since the Missing Mults report it opened was deleted
      (2026-08-29). Not Ctrl+Alt+O: that is AltGr+O, a letter (o-acute) on a
      Polish keyboard. *)
    (acId: 10519; acCtrl: true ; acAlt: false; acShift: false; acKey: $4F; acDisplay: 'Ctrl+O'; acInstall: true),   // menu_swap_operator
    (acId: 10557; acCtrl: true ; acAlt: true ; acShift: false; acKey: $4D; acDisplay: 'Ctrl+Alt+M'; acInstall: true),   // menu_windowsmanager
    (* Alt+H IS GONE (2026-09-07) with Help -> Contents and the CHM viewer.

      Note acInstall was TRUE: unlike the menu row and its handler, both of
      which were {$IFDEF LANG_RUS}, this accelerator was installed in EVERY
      build -- so Alt+H has been dispatching command id 10602 to nothing at all
      in the English program. *)
    (acId: 10603; acCtrl: false; acAlt: true ; acShift: false; acKey: $4F; acDisplay: 'Alt+O'; acInstall: true),   // menu_download_latest_cty_dat
    (acId: 10608; acCtrl: true ; acAlt: false; acShift: false; acKey: $54; acDisplay: 'Ctrl+T'; acInstall: true),   // menu_repeat_pota_parks
    (acId: 10651; acCtrl: false; acAlt: false; acShift: false; acKey: $0D; acDisplay: 'Enter'; acInstall: true)    // no menu_ constant
  );

{ THE WIN32 ACCELERATOR TABLE IS GONE, AND IT HAD BEEN INERT SINCE THE LCL
  MIGRATION.

  BuildAcceleratorTable called CreateAcceleratorTable and the result was stored
  in tr4w_accelerators, which nothing then read: the only thing that can apply
  an HACCEL is TranslateAccelerator, and the hand-rolled GetMessage loop that
  called it was deleted when the program moved to Application.Run. So startup
  allocated a Win32 accelerator table, checked it was non-zero, and left it to
  be reclaimed at exit.

  ACCELERATORS ITSELF STAYS. It is the one table saying which keystroke means
  which command, and uAppInputHooks reads it directly in an LCL key handler --
  which is the mechanism now. Only the half that handed a copy to Windows is
  deleted. }

(* What a command's keystroke is called, or '' when it has no binding.

  NOTHING ON SCREEN READS THIS ANY MORE (2026-09-26). It fed the menu caption
  while a row the menu could not own had to advertise its key in its own label;
  NY4I removed that, so every displayed keystroke comes from TMenuItem.ShortCut
  and the widget set. What is left is the tests and any diagnostic that wants to
  NAME a keystroke, which is worth keeping: acDisplay is the only place the
  spelling of a key exists as text. *)
function AcceleratorDisplayFor(const aId: Word): string;

(* EVERY keystroke a command answers, in table order, joined by aSeparator --
  '' when it has none. 10317 has two (Alt+P and Ctrl+Alt+W); AcceleratorDisplayFor
  names only the first. The How do I window (uHowDoI) shows them all, because
  "which key does this" is the question it answers. *)
function AcceleratorDisplaysFor(const aId: Word; const aSeparator: string): string;

(* IS THIS KEYSTROKE TYPING, NOT A COMMAND? AltGr, the right Alt key, arrives
  as Ctrl+Alt on a European keyboard, and with a digit it types a character:
  AltGr+2 is the at sign on a Spanish one. So a Ctrl+Alt+digit row is not
  answered while the right Alt key is down. *)
function AltGrTypesInstead(const aRow: TAcceleratorRow; aRightAltDown: boolean): boolean;

implementation

function AltGrTypesInstead(const aRow: TAcceleratorRow; aRightAltDown: boolean): boolean;
begin
   Result := aRightAltDown and aRow.acCtrl and aRow.acAlt and
             (aRow.acKey >= VK_0) and (aRow.acKey <= VK_9);
end;

function AcceleratorDisplaysFor(const aId: Word; const aSeparator: string): string;
var
   i: integer;
begin
   Result := '';
   for i := Low(ACCELERATORS) to High(ACCELERATORS) do
      begin
      if ACCELERATORS[i].acId = aId then
         begin
         if Result <> '' then
            begin
            Result := Result + aSeparator;
            end;
         Result := Result + ACCELERATORS[i].acDisplay;
         end;
      end;
end;

function AcceleratorDisplayFor(const aId: Word): string;
var
   i: integer;
begin
   Result := '';
   for i := Low(ACCELERATORS) to High(ACCELERATORS) do
      begin
      if ACCELERATORS[i].acId = aId then
         begin
         Result := ACCELERATORS[i].acDisplay;
         Exit;
         end;
      end;
end;

end.
