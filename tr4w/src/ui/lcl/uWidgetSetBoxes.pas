unit uWidgetSetBoxes;

(* EVERY MESSAGE BOX THE PROGRAM COULD OPEN, CAUGHT BEFORE IT OPENS, ON EVERY PLATFORM.

  For a run with nobody there: --unattended (uUnattendedGuard) and the unit tests
  (uTestMessageBoxes). In an ordinary run nothing calls this.

  WHY NOT Application.ModalStarted ALONE: only Win32 raises it for a message box. On
  gtk2 the box is the widget set's own, so an unattended run waited at it for ever
  (issue 543, measured 2026-12-25: exit 124 at the time limit, where Windows ends
  with 5). A window shown with ShowModal does raise it everywhere; that half stays
  with the callers.

  WHY NOT InterfaceBase.PromptDialogFunction, the hook that is made for this: it is
  only what the LCL's own TWidgetSet.PromptUser asks. gtk2 and Cocoa override
  PromptUser with a box of their own and never look at it, and Win32 looks at it only
  where the newer task dialog is not to be had.

  EVERY BOX GOES THROUGH THREE VIRTUAL METHODS OF THE WIDGET SET: ShowMessage,
  MessageDlg and Application.MessageBox through PromptUser, the ...Pos forms through
  PromptUserAtXY, QuestionDlg through AskUser. The class below overrides them and
  nothing else, and CatchMessageBoxes makes the one widget set the program has an
  instance of it. *)

{$IFDEF FPC}{$MODE Delphi}{$MODESWITCH UnicodeStrings}{$ENDIF}

interface

type
   (* Told what a box says instead of the box. It may end the program; if it comes
     back, the box is answered with Cancel. *)
   TBoxCaught = procedure(const aMessage: string);

(* From now on, for the rest of the run. Raises when the widget set is not the one of
  this platform: a caller that relies on this must not go on without it. *)
procedure CatchMessageBoxes(const aCaught: TBoxCaught);

implementation

uses
   SysUtils, Dialogs, Controls,
   InterfaceBase,
   {$IFDEF WINDOWS}
   Win32Int;
   {$ENDIF}
   {$IFDEF DARWIN}
   CocoaInt;
   {$ENDIF}
   {$IFDEF LINUX}
   Gtk2Int;
   {$ENDIF}

type
   TPlatformWidgetSet = {$IFDEF WINDOWS}TWin32WidgetSet{$ENDIF}
                        {$IFDEF DARWIN}TCocoaWidgetSet{$ENDIF}
                        {$IFDEF LINUX}TGtk2WidgetSet{$ENDIF};

   (* No field of its own: an instance of the platform's class becomes one. *)
   TBoxlessWidgetSet = class(TPlatformWidgetSet)
   public
      function PromptUser(const DialogCaption, DialogMessage: AnsiString;
                          DialogType: longint; Buttons: PLongint;
                          ButtonCount, DefaultIndex, EscapeResult: longint): longint; override;
      function PromptUserAtXY(const DialogCaption, DialogMessage: AnsiString;
                              DialogType: longint; Buttons: PLongint;
                              ButtonCount, DefaultIndex, EscapeResult: longint;
                              X, Y: longint): longint; override;
      function AskUser(const DialogCaption, DialogMessage: AnsiString;
                       DialogType: longint; Buttons: TDialogButtons;
                       HelpCtx: longint): longint; override;
   end;

var
   GCaught: TBoxCaught = nil;

function TBoxlessWidgetSet.PromptUser(const DialogCaption, DialogMessage: AnsiString;
                                      DialogType: longint; Buttons: PLongint;
                                      ButtonCount, DefaultIndex, EscapeResult: longint): longint;
begin
   GCaught(UTF8Decode(DialogMessage));
   Result := EscapeResult;
end;

function TBoxlessWidgetSet.PromptUserAtXY(const DialogCaption, DialogMessage: AnsiString;
                                          DialogType: longint; Buttons: PLongint;
                                          ButtonCount, DefaultIndex, EscapeResult: longint;
                                          X, Y: longint): longint;
begin
   GCaught(UTF8Decode(DialogMessage));
   Result := EscapeResult;
end;

function TBoxlessWidgetSet.AskUser(const DialogCaption, DialogMessage: AnsiString;
                                   DialogType: longint; Buttons: TDialogButtons;
                                   HelpCtx: longint): longint;
begin
   GCaught(UTF8Decode(DialogMessage));
   Result := mrCancel;
end;

procedure CatchMessageBoxes(const aCaught: TBoxCaught);
begin
   GCaught := aCaught;
   if WidgetSet.ClassType = TBoxlessWidgetSet then
      begin
      Exit;
      end;
   if (WidgetSet.ClassType <> TPlatformWidgetSet) or
      (TBoxlessWidgetSet.InstanceSize <> TPlatformWidgetSet.InstanceSize) then
      begin
      raise Exception.Create(AnsiString('the widget set is not the one of this platform: '
                                        + string(WidgetSet.ClassName)));
      end;
   (* An object's first field is its class. *)
   PPointer(WidgetSet)^ := Pointer(TBoxlessWidgetSet);
end;

end.
