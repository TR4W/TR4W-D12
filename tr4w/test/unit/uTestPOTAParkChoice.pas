(*
  THE PARKS AN ACTIVATOR CHOOSES (issue 398, 2026-12-20): what a typed or
  pasted text means, adding, removing and the same park twice
  (uPOTAParkChoice), and the search over the park list (uPOTAParks). The
  control that shows them is uTestParkListFrame's.
*)
unit uTestPOTAParkChoice;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TPOTAParkChoiceTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure CheckAdd(const aText, aList, aRefused, aAlready: string);
      procedure Test_SplittingATypedText;
      procedure Test_ReferencesOrAName;
      procedure Test_TheParkAtTheCaret;
      procedure Test_AddingWhatIsTyped;
      procedure Test_ABareNumberTakesTheFirstParksPrefix;
      procedure Test_TheSameParkIsNotAddedTwice;
      procedure Test_RemovingAPark;
      procedure Test_TheChosenParksAreACopy;
      procedure Test_AParkAsALine;
      procedure Test_TheSearchFindsByNameAndReference;
      procedure Test_TheSearchPutsTheBestFirst;
      procedure Test_TheSearchIsCappedAndCountsTheRest;
      procedure Test_AnObserverHearsAListArrive;
   end;

(* A small park list, in place of whatever is loaded; the parks frame's tests
  use it too. *)
procedure LoadTestParks;

implementation

uses
   Classes,
   SysUtils,
   uPOTAReference,
   uPOTAParkChoice,
   uPOTAParks;

procedure LoadTestParks;
var
   parks: TStringList;
begin
   parks := TStringList.Create;
   parks.Sorted := True;
   parks.Add('CA-0014=Cape Breton Highlands'#9'1'#9'CA-NS');
   parks.Add('US-0014=Cumberland Gap National Historical Park'#9'291'#9'US-KY,US-TN,US-VA');
   parks.Add('US-0100=Old Cumberland Trail'#9'291'#9'US-TN');
   parks.Add('US-1234=Lake Louisa State Park'#9'291'#9'US-FL');
   parks.Add('US-12345=Fort 0014 Preserve'#9'291'#9'US-GA');
   ApplyLoadedParks(parks);
end;

procedure TPOTAParkChoiceTests.CheckAdd(const aText, aList, aRefused, aAlready: string);
var
   choice: TPOTAParkChoice;
   report: TParkAddReport;
begin
   choice := TPOTAParkChoice.Create;
   report := TParkAddReport.Create;
   try
      choice.AddTyped(aText, report);
      CheckEquals(aList, choice.CommaList, aText + ': the list');
      CheckEquals(aRefused, ParksForDisplay(report.Refused), aText + ': refused');
      CheckEquals(aAlready, ParksForDisplay(report.AlreadyThere), aText + ': already there');
      CheckEquals(choice.Count, Length(report.Added), aText + ': every park is reported');
      CheckEquals(aList, NormalizedPOTAParkList(choice.CommaList),
                  aText + ': the value is the one form downstream reads');
   finally
      report.Free;
      choice.Free;
   end;
end;

procedure TPOTAParkChoiceTests.Test_SplittingATypedText;
begin
   BeginTest('Test_SplittingATypedText');
   CheckEquals('a, b, c', ParksForDisplay(SplitTypedParks('a,b,c')), 'commas');
   CheckEquals('a, b, c', ParksForDisplay(SplitTypedParks('a b  c')), 'spaces');
   CheckEquals('a, b, c', ParksForDisplay(SplitTypedParks(' a , b,,'#9'c'#13#10)), 'both, and stray ones');
   CheckEquals('a, b', ParksForDisplay(SplitTypedParks('a;b')), 'a semicolon');
   CheckEquals(0, Length(SplitTypedParks(' , ')), 'nothing');
   CheckEquals(0, Length(SplitTypedParks('')), 'empty');
end;

procedure TPOTAParkChoiceTests.Test_ReferencesOrAName;
begin
   BeginTest('Test_ReferencesOrAName');
   CheckTrue(IsParkReferenceText('US-1234'), 'a reference');
   CheckTrue(IsParkReferenceText('us1234 US-3432'), 'two');
   CheckTrue(IsParkReferenceText('US-1234 rubbish'), 'one whole reference is enough');
   CheckTrue(IsParkReferenceText('US-12'), 'a slip is a reference, refused as one');
   CheckTrue(IsParkReferenceText('1234'), 'a bare number');
   CheckFalse(IsParkReferenceText('Cumberland Gap'), 'a name');
   CheckFalse(IsParkReferenceText('Fort 1812'), 'a name with a number in it');
   CheckFalse(IsParkReferenceText('US-'), 'not yet anything');
   CheckFalse(IsParkReferenceText(''), 'empty');
end;

procedure TPOTAParkChoiceTests.Test_AddingWhatIsTyped;
begin
   BeginTest('Test_AddingWhatIsTyped');
   CheckAdd('US-1234', 'US-1234', '', '');
   (* What NY4I typed, and was refused later for. *)
   CheckAdd('US-1234 US-3432', 'US-1234,US-3432', '', '');
   CheckAdd('US-1234, US-3432', 'US-1234,US-3432', '', '');
   CheckAdd('US-1234,US-3432,CA-00001', 'US-1234,US-3432,CA-00001', '', '');
   CheckAdd('us-1234 US3432', 'US-1234,US-3432', '', '');
   CheckAdd('US-1234 US-12 K-1234 US-3432', 'US-1234,US-3432', 'US-12, K-1234', '');
   CheckAdd('US-1234567', '', 'US-1234567', '');
   CheckAdd('', '', '', '');
end;

procedure TPOTAParkChoiceTests.Test_ABareNumberTakesTheFirstParksPrefix;
begin
   BeginTest('Test_ABareNumberTakesTheFirstParksPrefix');
   CheckAdd('CA-0001 0002', 'CA-0001,CA-0002', '', '');
   CheckAdd('1234', '', '1234', '');
   CheckAdd('US-0001 599', 'US-0001', '599', '');
end;

procedure TPOTAParkChoiceTests.Test_TheSameParkIsNotAddedTwice;
begin
   BeginTest('Test_TheSameParkIsNotAddedTwice');
   CheckAdd('US-1234 us-1234', 'US-1234', '', 'US-1234');
   CheckAdd('US-1234,US-3432,US1234', 'US-1234,US-3432', '', 'US-1234');
end;

procedure TPOTAParkChoiceTests.Test_RemovingAPark;
var
   choice: TPOTAParkChoice;
   report: TParkAddReport;
begin
   BeginTest('Test_RemovingAPark');
   choice := TPOTAParkChoice.Create;
   report := TParkAddReport.Create;
   try
      choice.AddTyped('US-0001 US-0002 US-0003', report);
      choice.Delete(1);
      CheckEquals('US-0001,US-0003', choice.CommaList, 'the middle one');
      choice.Delete(5);
      choice.Delete(-1);
      CheckEquals('US-0001,US-0003', choice.CommaList, 'no such row changes nothing');
      choice.Delete(0);
      choice.Delete(0);
      CheckEquals('', choice.CommaList, 'none left');
      CheckEquals(0, choice.Count, 'and none counted');
   finally
      report.Free;
      choice.Free;
   end;
end;

procedure TPOTAParkChoiceTests.Test_TheChosenParksAreACopy;
var
   choice: TPOTAParkChoice;
   report: TParkAddReport;
   parks: TPOTAParkArray;
begin
   BeginTest('Test_TheChosenParksAreACopy');
   choice := TPOTAParkChoice.Create;
   report := TParkAddReport.Create;
   try
      choice.AddTyped('US-0001', report);
      parks := choice.Parks;
      parks[0] := 'XX-9999';
      CheckEquals('US-0001', choice.CommaList, 'a caller cannot change the list');
   finally
      report.Free;
      choice.Free;
   end;
end;

procedure TPOTAParkChoiceTests.Test_AParkAsALine;
begin
   BeginTest('Test_AParkAsALine');
   CheckEquals('US-0014  Cumberland Gap (US-KY, US-TN, US-VA)',
               ParkLine('US-0014', 'Cumberland Gap', 'US-KY,US-TN,US-VA'), 'all of it');
   CheckEquals('US-9999', ParkLine('US-9999', '', ''), 'a park the list does not hold');
end;

function Found(const aText: string; aLimit: integer = 10): string;
var
   search: TPOTAParkSearch;
   i: integer;
begin
   Result := '';
   search := TPOTAParkSearch.Create(aText, aLimit);
   try
      for i := 0 to search.Count - 1 do
         begin
         Result := Result + search.Reference[i] + ' ';
         end;
   finally
      search.Free;
   end;
   Result := Trim(Result);
end;

(* Issue 515: '|' is the caret; '!' after the park says it is complete. *)
procedure TPOTAParkChoiceTests.Test_TheParkAtTheCaret;

   function At(const aText: string): string;
   var
      caret: integer;
      complete: boolean;
   begin
      caret := Pos('|', aText) - 1;
      Result := TypedParkAt(Copy(aText, 1, caret) + Copy(aText, caret + 2, MaxInt),
                            caret, 'US-0001', complete);
      if complete then
         begin
         Result := Result + '!';
         end;
   end;

begin
   BeginTest('Test_TheParkAtTheCaret');
   CheckEquals('US-1880', At('1880|'), 'typed so far');
   CheckEquals('US-1880!', At('1880 |'), 'and left');
   CheckEquals('', At('1880 434|'), 'half a number is no park');
   CheckEquals('US-4345', At('1880 4345|'), 'the second one, not the first');
   CheckEquals('US-1880', At('18|80 4345'), 'the caret moved back');
   CheckEquals('US-1880', At('|1880 4345'), 'to the start');
   CheckEquals('US-43456!', At('1880 43456|'), 'five digits are all there are');
   CheckEquals('', At('1880 599|'), 'a report is no park');
   CheckEquals('US-4562!', At('us4562@us-ca|'), 'with its location');
   CheckEquals('', At('|'), 'nothing typed');
end;

procedure TPOTAParkChoiceTests.Test_TheSearchFindsByNameAndReference;
var
   search: TPOTAParkSearch;
begin
   BeginTest('Test_TheSearchFindsByNameAndReference');
   LoadTestParks;
   CheckEquals('US-1234', Found('louisa'), 'part of a name, any case');
   CheckEquals('US-1234', Found(' LOUISA '), 'spaces around it');
   CheckEquals('US-0014', Found('cumberland gap'), 'two words');
   CheckEquals('', Found('nowhere'), 'no such park');
   CheckEquals('', Found(''), 'nothing asked');
   CheckEquals('', Found('US-FL'), 'the place is shown, not searched');

   search := TPOTAParkSearch.Create('us-0014', 10);
   try
      CheckEquals(1, search.Count, 'one');
      CheckEquals('US-0014', search.Reference[0], 'its reference');
      CheckEquals('Cumberland Gap National Historical Park', search.Name[0], 'its name');
      CheckEquals('US-KY,US-TN,US-VA', search.Locations[0], 'its places');
   finally
      search.Free;
   end;
end;

procedure TPOTAParkChoiceTests.Test_TheSearchPutsTheBestFirst;
begin
   BeginTest('Test_TheSearchPutsTheBestFirst');
   LoadTestParks;
   CheckEquals('US-1234 US-12345', Found('US-1234'), 'the whole reference, then the longer');
   CheckEquals('CA-0014 US-0014 US-12345', Found('0014'), 'the number, then a name that holds it');
   CheckEquals('US-0014 US-0100', Found('cumber'), 'a name that begins with it, then the rest');
end;

procedure TPOTAParkChoiceTests.Test_TheSearchIsCappedAndCountsTheRest;
var
   search: TPOTAParkSearch;
begin
   BeginTest('Test_TheSearchIsCappedAndCountsTheRest');
   LoadTestParks;
   search := TPOTAParkSearch.Create('US-', 2);
   try
      CheckEquals(2, search.Count, 'no more than asked for');
      CheckEquals(4, search.Total, 'and how many there are');
   finally
      search.Free;
   end;
end;

type
   TListWatcher = class
   public
      Heard: integer;
      procedure Hear(Sender: TObject);
   end;

procedure TListWatcher.Hear(Sender: TObject);
begin
   Inc(Heard);
end;

procedure TPOTAParkChoiceTests.Test_AnObserverHearsAListArrive;
var
   watcher: TListWatcher;
begin
   BeginTest('Test_AnObserverHearsAListArrive');
   watcher := TListWatcher.Create;
   try
      AddPOTAListObserver(watcher.Hear);
      LoadTestParks;
      CheckEquals(1, watcher.Heard, 'told once');
      CheckEquals(Ord(plsLoaded), Ord(POTAListState), 'and it is loaded');
      RemovePOTAListObserver(watcher.Hear);
      LoadTestParks;
      CheckEquals(1, watcher.Heard, 'not after it is taken off');
   finally
      RemovePOTAListObserver(watcher.Hear);
      watcher.Free;
   end;
end;

procedure TPOTAParkChoiceTests.RunAllTests;
begin
   Test_SplittingATypedText;
   Test_ReferencesOrAName;
   Test_TheParkAtTheCaret;
   Test_AddingWhatIsTyped;
   Test_ABareNumberTakesTheFirstParksPrefix;
   Test_TheSameParkIsNotAddedTwice;
   Test_RemovingAPark;
   Test_TheChosenParksAreACopy;
   Test_AParkAsALine;
   Test_TheSearchFindsByNameAndReference;
   Test_TheSearchPutsTheBestFirst;
   Test_TheSearchIsCappedAndCountsTheRest;
   Test_AnObserverHearsAListArrive;
end;

end.
