unit uTestStateDistance;

(* THE STATES NEAR US FOR A CLUSTER COMMAND, {MY_STATE_DISTANCE:200} (issue 426).
   The expected lists were worked out apart from this code, from the Census state
   outlines and the same boxes. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TStateDistanceTests = class(TTestCase)
   private
      procedure TestTheIssuesExample;
      procedure TestTheUnit;
      procedure TestOtherPlaces;
      procedure TestAlaskaDoesNotCircleTheWorld;
      procedure TestNoListToGive;
      procedure TestTheTokenIsKnown;
      procedure TestInACommand;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uClusterTokens,
   uStateDistance;

const
   IN_MILES = True;
   IN_KM    = False;

procedure TStateDistanceTests.TestTheIssuesExample;
begin
   BeginTest('TestTheIssuesExample');
   CheckEquals('FL,GA', StateDistanceTokenValue('MY_STATE_DISTANCE:200', 'EL87', IN_MILES),
               '200 miles from the middle of EL87');
   CheckEquals('FL,GA,AL,SC', StateDistanceTokenValue('MY_STATE_DISTANCE:350', 'EL87', IN_MILES),
               '350 miles, nearest first');
   CheckEquals('FL,GA', StateDistanceTokenValue('MY_STATE_DISTANCE:200', 'EL88pa', IN_MILES),
               '200 miles from a six-character grid');
   CheckEquals('FL', StateDistanceTokenValue('MY_STATE_DISTANCE:200', 'EL88pa', IN_KM),
               'and 200 km');
end;

procedure TStateDistanceTests.TestTheUnit;
begin
   BeginTest('TestTheUnit');
   CheckEquals('FL', StateDistanceTokenValue('MY_STATE_DISTANCE:200', 'EL87', IN_KM),
               '200 km is less than 200 miles');
   CheckEquals('FL,GA', StateDistanceTokenValue('MY_STATE_DISTANCE:350', 'EL87', IN_KM), '350 km');
end;

procedure TStateDistanceTests.TestOtherPlaces;
begin
   BeginTest('TestOtherPlaces');
   CheckEquals('WA,OR', StatesWithinDistance('CN87', 322), 'the north-west corner');
   CheckEquals('HI', StatesWithinDistance('BL11', 322), 'Hawaii stands alone');
   CheckEquals('PR,VI', StatesWithinDistance('FK68', 322), 'and the territories are there');
   CheckEquals('GU,MP', StatesWithinDistance('QK23', 322), 'east of Greenwich too');
end;

procedure TStateDistanceTests.TestAlaskaDoesNotCircleTheWorld;
begin
   BeginTest('TestAlaskaDoesNotCircleTheWorld');
   CheckEquals('', StatesWithinDistance('IO91', 322), 'London is in the latitudes of Alaska');
   CheckEquals('', StatesWithinDistance('DO33', 322), 'and so is Alberta');
   CheckEquals('AK', StatesWithinDistance('BP51', 322), 'Anchorage');
   CheckEquals('AK', StatesWithinDistance('RO62', 322), 'the Aleutians west of the date line, once');
end;

procedure TStateDistanceTests.TestNoListToGive;
begin
   BeginTest('TestNoListToGive');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:200', '', IN_MILES), 'no grid');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:200', 'ZZ99', IN_MILES), 'not a grid');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE', 'EL87', IN_MILES), 'no distance');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:', 'EL87', IN_MILES), 'a blank one');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:NEAR', 'EL87', IN_MILES), 'a word');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:0', 'EL87', IN_MILES), 'zero');
   CheckEquals('', StateDistanceTokenValue('MY_STATE_DISTANCE:-5', 'EL87', IN_MILES), 'below zero');
end;

procedure TStateDistanceTests.TestTheTokenIsKnown;
begin
   BeginTest('TestTheTokenIsKnown');
   CheckTrue(IsStateDistanceToken('MY_STATE_DISTANCE:200'), 'with a number');
   CheckTrue(IsStateDistanceToken('MY_STATE_DISTANCE'), 'without one: known, so it stops the command');
   CheckFalse(IsStateDistanceToken('MY_STATE'), 'MY_STATE is another token');
   CheckFalse(IsStateDistanceToken('MY_STATE_DISTANCES'), 'and a misspelling is none');
end;

function Lookup(const aToken: string; out aValue: string): boolean;
begin
   Result := IsStateDistanceToken(aToken);
   aValue := StateDistanceTokenValue(aToken, 'EL87', IN_MILES);
end;

procedure TStateDistanceTests.TestInACommand;
var
   wire: AnsiString;
   blocking: string;
begin
   BeginTest('TestInACommand');
   CheckTrue(ComposeClusterCommand('set/dx/filter spotterstate=[{my_state_distance:200}]', Lookup,
                                   wire, blocking), 'it is sent');
   CheckEquals('set/dx/filter spotterstate=[FL,GA]', string(wire), 'with the list in the brackets');
   CheckFalse(ComposeClusterCommand('spotterstate=[{MY_STATE_DISTANCE:far}]', Lookup, wire, blocking),
              'a distance that is no number stops the command');
   CheckEquals('MY_STATE_DISTANCE:FAR', blocking, 'and is named');

   (* EVERY STATE THERE IS, in the shipped sample's own filter: too long to send, and
      half of it would be another filter. *)
   CheckFalse(ComposeClusterCommand('set/dx/filter call=NY4I or (not skimmer and spottercont=NA) or ' +
                 '((skimmer and unique>2) and  not skimbusted and ' +
                 '(spotterstate=[{MY_STATE_DISTANCE:10000}]))', Lookup, wire, blocking),
              'a list of every state is refused');
   CheckEquals('', blocking, 'for its length');
   CheckEquals(']))', Copy(string(wire), Length(wire) - 2, 3), 'and is not cut');
end;

procedure TStateDistanceTests.RunAllTests;
begin
   TestTheIssuesExample;
   TestTheUnit;
   TestOtherPlaces;
   TestAlaskaDoesNotCircleTheWorld;
   TestNoListToGive;
   TestTheTokenIsKnown;
   TestInACommand;
end;

end.
