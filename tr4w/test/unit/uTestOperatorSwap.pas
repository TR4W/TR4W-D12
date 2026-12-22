unit uTestOperatorSwap;

(* PASSING THE MIC (issue 508) -- uOperatorSwap's two decisions, and how the
  program reaches them.

  - A login that changes the call makes the old one the previous operator;
    the swap then logs that one in, so A -> B -> A -> B is one key each way.
  - Logging the same call in again (in any case) keeps the previous operator.
  - With no previous operator, or one equal to the current, the swap's target
    is '' and the login prompt opens instead.
  - An empty old call is never kept.
  - The command has its own key (Ctrl+O), and a click on the operator panel is
    wired on the streamed main form.

  The tokens are not callsigns: the leaf checks nothing (ApplyOperatorLogin
  does), and the tests must not name a real station. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TOperatorSwapTests = class(TTestCase)
   protected
      procedure Test_SwapGoesBackAndForth;
      procedure Test_TheSameCallTwiceKeepsThePrevious;
      procedure Test_NoPreviousOpensThePrompt;
      procedure Test_AnEmptyOldCallIsNeverKept;
      procedure Test_TheCommandHasItsKeyAndThePanelIsWired;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   VC,
   uAccelerators,
   uMainForm,
   uTestMainFormHarness,
   uOperatorSwap;

procedure TOperatorSwapTests.Test_SwapGoesBackAndForth;
var
   previous, current, target: string;
begin
   BeginTest('Test_SwapGoesBackAndForth');
   (* The station's own call is in; the second operator logs in. *)
   previous := '';
   current := 'NY4I';
   previous := PreviousOperatorAfterLogin(previous, current, 'OPB');
   current := 'OPB';
   CheckEquals('NY4I', previous, 'the first change keeps the call going out');

   (* Swap: back to the first operator, and the second becomes previous. *)
   target := SwapOperatorTarget(previous, current);
   CheckEquals('NY4I', target, 'the swap logs in the previous operator');
   previous := PreviousOperatorAfterLogin(previous, current, target);
   current := target;
   CheckEquals('OPB', previous, 'after the swap the second operator is previous');

   (* And again: one key each way. *)
   target := SwapOperatorTarget(previous, current);
   CheckEquals('OPB', target, 'the second swap goes back to the second operator');
   previous := PreviousOperatorAfterLogin(previous, current, target);
   current := target;
   CheckEquals('NY4I', previous, 'and the first is previous again');
end;

procedure TOperatorSwapTests.Test_TheSameCallTwiceKeepsThePrevious;
begin
   BeginTest('Test_TheSameCallTwiceKeepsThePrevious');
   CheckEquals('NY4I', PreviousOperatorAfterLogin('NY4I', 'OPB', 'OPB'),
               'logging the current operator in again changes nothing');
   CheckEquals('NY4I', PreviousOperatorAfterLogin('NY4I', 'OPB', 'opb'),
               'nor does the same call typed in lower case');
   CheckEquals('NY4I', PreviousOperatorAfterLogin('NY4I', 'OPB ', ' OPB'),
               'nor the same call with blanks around it');
   CheckEquals('OPB', PreviousOperatorAfterLogin('NY4I', 'opb', 'OPC'),
               'a changed call keeps the old one, in capitals');
end;

procedure TOperatorSwapTests.Test_NoPreviousOpensThePrompt;
begin
   BeginTest('Test_NoPreviousOpensThePrompt');
   CheckEquals('', SwapOperatorTarget('', 'NY4I'),
               'nobody logged in before: the prompt opens');
   CheckEquals('', SwapOperatorTarget('  ', 'NY4I'),
               'blanks are nobody');
   CheckEquals('', SwapOperatorTarget('NY4I', 'ny4i'),
               'the previous operator is the current one: the prompt opens');
end;

procedure TOperatorSwapTests.Test_AnEmptyOldCallIsNeverKept;
begin
   BeginTest('Test_AnEmptyOldCallIsNeverKept');
   CheckEquals('', PreviousOperatorAfterLogin('', '', 'NY4I'),
               'no operator going out: still nobody to swap back to');
   CheckEquals('OPB', PreviousOperatorAfterLogin('OPB', '', 'NY4I'),
               'no operator going out keeps the previous one');
end;

procedure TOperatorSwapTests.Test_TheCommandHasItsKeyAndThePanelIsWired;
begin
   BeginTest('Test_TheCommandHasItsKeyAndThePanelIsWired');
   CheckEquals('Ctrl+O', AcceleratorDisplayFor(menu_swap_operator),
               'the swap command answers Ctrl+O');
   CheckEquals('Ctrl+Alt+I', AcceleratorDisplayFor(menu_login),
               'the login prompt kept its key');

   (* THE CLICK IS WIRED ON THE STREAMED FORM (Loaded), not only in a
     running program. It is not raised here: it opens a modal prompt. *)
   EnsureTestMainForm;
   try
      CheckTrue(TR4WMainForm.pnlCurrentOperator <> nil, 'the operator panel streams');
      CheckTrue(Assigned(TR4WMainForm.pnlCurrentOperator.OnClick),
                'a click on the operator panel is handled');
   finally
      ReleaseTestMainForm;
   end;
end;

procedure TOperatorSwapTests.RunAllTests;
begin
   Test_SwapGoesBackAndForth;
   Test_TheSameCallTwiceKeepsThePrevious;
   Test_NoPreviousOpensThePrompt;
   Test_AnEmptyOldCallIsNeverKept;
   Test_TheCommandHasItsKeyAndThePanelIsWired;
end;

end.
