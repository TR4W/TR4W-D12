unit uTestMessageBoxes;
{$I ..\..\src\tr4w.inc}

(* NO MESSAGE BOX OPENS IN A TEST RUN, ON ANY PLATFORM.

  Nobody is there to press OK, so a real box holds the whole suite. A test that
  expects one listens (OnTestBox). A box nobody listens for is a failed check of
  the test that is running, with the box's words, and the run goes on.

  WHY NOT InterfaceBase.PromptDialogFunction, the hook that is made for this: it
  is only what the LCL's own TWidgetSet.PromptUser asks. gtk2 and Cocoa override
  PromptUser with a box of their own and never look at it, and Win32 looks at it
  only where the newer task dialog is not to be had. So on Linux a test that had
  replaced it waited for ever.

  EVERY BOX GOES THROUGH THREE VIRTUAL METHODS OF THE WIDGET SET: ShowMessage,
  MessageDlg and Application.MessageBox through PromptUser, the ...Pos forms
  through PromptUserAtXY, QuestionDlg through AskUser. The class below overrides
  them and nothing else, and KeepBoxesFromOpening makes the one widget set the
  program has an instance of it.

  A window shown with ShowModal waits as well. That raises, which RunSuite turns
  into a failure with the test's name. *)

interface

uses
   uTR4WTestFramework;

type
   TBoxListener = procedure(const aMessage: string);

var
   (* Told what a box says; the box is then answered with Cancel. nil: no box is
     expected. Set it and put it back in the same test. *)
   OnTestBox: TBoxListener = nil;

(* Once, before the first suite. *)
procedure KeepBoxesFromOpening;

type
   TMessageBoxTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_ABoxNobodyExpectsFails;
      procedure Test_ABoxIsHeard;
      procedure Test_AWindowThatWaitsFails;
   end;

implementation

uses
   SysUtils, Forms, Dialogs, Controls, LCLType,   (* MB_OKCANCEL *)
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

   TModalGuard = class
      procedure ModalBeginning(Sender: TObject);
   end;

var
   GModalGuard: TModalGuard = nil;

procedure Heard(const aMessage: AnsiString);
var
   said: string;
begin
   said := UTF8Decode(aMessage);
   if Assigned(OnTestBox) then
      begin
      OnTestBox(said);
      end
   else
      begin
      FailRunningTest('a message box nobody expects: ' + said);
      end;
end;

function TBoxlessWidgetSet.PromptUser(const DialogCaption, DialogMessage: AnsiString;
                                      DialogType: longint; Buttons: PLongint;
                                      ButtonCount, DefaultIndex, EscapeResult: longint): longint;
begin
   Heard(DialogMessage);
   Result := EscapeResult;
end;

function TBoxlessWidgetSet.PromptUserAtXY(const DialogCaption, DialogMessage: AnsiString;
                                          DialogType: longint; Buttons: PLongint;
                                          ButtonCount, DefaultIndex, EscapeResult: longint;
                                          X, Y: longint): longint;
begin
   Heard(DialogMessage);
   Result := EscapeResult;
end;

function TBoxlessWidgetSet.AskUser(const DialogCaption, DialogMessage: AnsiString;
                                   DialogType: longint; Buttons: TDialogButtons;
                                   HelpCtx: longint): longint;
begin
   Heard(DialogMessage);
   Result := mrCancel;
end;

procedure TModalGuard.ModalBeginning(Sender: TObject);
begin
   (* The level was counted up before this was called, and the window that will
     not open now counts it down for nobody. *)
   Application.ModalFinished;
   raise ETestFailed.Create('a window that waits for an answer was about to open');
end;

procedure KeepBoxesFromOpening;
begin
   if GModalGuard <> nil then
      begin
      Exit;
      end;
   if (WidgetSet.ClassType <> TPlatformWidgetSet) or
      (TBoxlessWidgetSet.InstanceSize <> TPlatformWidgetSet.InstanceSize) then
      begin
      raise Exception.Create('the widget set is not the one the tests know: '
                             + string(WidgetSet.ClassName));
      end;
   (* An object's first field is its class. *)
   PPointer(WidgetSet)^ := Pointer(TBoxlessWidgetSet);

   GModalGuard := TModalGuard.Create;
   Application.AddOnModalBeginHandler(GModalGuard.ModalBeginning);
end;

type
   (* Not registered: they fail on purpose, so they are run Quiet. *)
   TBoxFixture = class(TTestCase)
   public
      procedure RunAllTests; override;
   end;

   TModalFixture = class(TTestCase)
   public
      procedure RunAllTests; override;
   end;

var
   GHeard: string = '';

procedure WriteDown(const aMessage: string);
begin
   GHeard := GHeard + aMessage + ' | ';
end;

(* One of each kind. *)
procedure OpenTheBoxes;
begin
   ShowMessage('one');
   MessageDlg('two', mtError, [mbOK], 0);
   MessageDlgPos('three', mtError, [mbYes, mbNo], 0, 10, 10);
   QuestionDlg('title', 'four', mtConfirmation, [mrYes, 'Yes', mrNo, 'No'], 0);
   Application.MessageBox('five', 'title', MB_OKCANCEL);
end;

procedure TBoxFixture.RunAllTests;
begin
   BeginTest('Test_OpensBoxes');
   OpenTheBoxes;
end;

procedure TModalFixture.RunAllTests;
var
   form: TForm;
begin
   BeginTest('Test_OpensAWindow');
   form := TForm.CreateNew(nil);
   try
      form.ShowModal;
   finally
      form.Free;
   end;
end;

procedure TMessageBoxTests.Test_ABoxNobodyExpectsFails;
var
   fixture: TBoxFixture;
   failed: integer;
begin
   BeginTest('Test_ABoxNobodyExpectsFails');
   fixture := TBoxFixture.Create('Boxes');
   try
      RunSuite(fixture, True);
      failed := fixture.FailCount;
   finally
      fixture.Free;
   end;
   CheckEquals(5, failed, 'each kind of box is one failure, and none of them waits');
end;

procedure TMessageBoxTests.Test_ABoxIsHeard;
begin
   BeginTest('Test_ABoxIsHeard');
   GHeard := '';
   OnTestBox := WriteDown;
   try
      OpenTheBoxes;
      CheckEquals(mrCancel, QuestionDlg('title', 'six', mtConfirmation, [mrYes, 'Yes', mrNo, 'No'], 0),
                  'and answered with Cancel');
   finally
      OnTestBox := nil;
   end;
   CheckEquals('one | two | three | four | five | six | ', GHeard, 'what each said');
end;

procedure TMessageBoxTests.Test_AWindowThatWaitsFails;
var
   fixture: TModalFixture;
   i: integer;
begin
   BeginTest('Test_AWindowThatWaitsFails');
   (* Twice: the first must not leave the LCL thinking a window is open. *)
   for i := 1 to 2 do
      begin
      fixture := TModalFixture.Create('Modal');
      try
         RunSuite(fixture, True);
         CheckEquals(1, fixture.FailCount, 'a window shown with ShowModal is a failure');
      finally
         fixture.Free;
      end;
      end;
   CheckEquals(0, Application.ModalLevel, 'and no window is counted as open');
end;

procedure TMessageBoxTests.RunAllTests;
begin
   Test_ABoxNobodyExpectsFails;
   Test_ABoxIsHeard;
   Test_AWindowThatWaitsFails;
end;

finalization
   (* Application goes later, with Interfaces, and opens nothing on its way. *)
   FreeAndNil(GModalGuard);

end.
