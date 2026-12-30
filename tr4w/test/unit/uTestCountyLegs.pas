unit uTestCountyLegs;

(* A CONTACT WITH SEVERAL COUNTIES COMES BACK FROM ADIF AS THE ROWS IT WAS (issue 541).
  uCountyLegs: the reading of the four fields, the way back from an ADIF county to the
  party's own place for every party, the round trip through a real log and the real
  export, and the lists that must not be used. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TCountyLegsTests = class(TTestCase)
   private
      FDir: string;
      FTrw: string;
      procedure NewStore(const aName: string);
      function Exported: string;
      procedure EmptyFolder;
   protected
      procedure Test_TheFieldsAreRead;
      procedure Test_EveryPartysCountyLeadsBackToItsPlace;
      procedure Test_TheRoundTrip;
      procedure Test_AListThatCannotBeUsedIsReported;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes, SysUtils, VC, utils_text, uSettingsModel, uADIF, uQsoMyFacts,
   uContestBase, uContestRegistry, uContestFactory, uContestStateQSOPartyBase,
   uNewContestHostArea, uRoverSession, uRoverState, uCountyLegs,
   uLogDatabase, uLogStore, uLogSource, uAppPaths,
   uTestContestObjects,       (* ShippedDomDir *)
   uTestRegisteredContests,   (* ContestsToWalk, ContestWho, HandleOf *)
   uMults,                    (* mo *)
   uSortedStringList,
   LogDom, LogDupe, FCONTEST, PostUnit, MainUnit;

const
   LINE_ID = '0123456789abcdef0123456789abcdef';

procedure TCountyLegsTests.Test_TheFieldsAreRead;
var
   counties: TADIFCountyList;
   problem: string;

   function Read(const aList, aPair: string): string;
   var
      i: integer;
   begin
      Result := '';
      if ReadADIFCounties(aList, aPair, counties, problem) then
         begin
         for i := 0 to High(counties) do
            begin
            Result := Result + '[' + counties[i] + ']';
            end;
         end;
   end;

begin
   BeginTest('Test_TheFieldsAreRead');
   CheckEquals('[NY,Kings][NY,Queens]', Read('', 'NY,Kings:NY,Queens'), 'the standard pair');
   CheckEquals('[IL,A][IL,B][IL,C]', Read('US_Counties:IL/A;US_Counties:IL/B;US_Counties:IL/C', ''),
               'our list, any number');
   CheckEquals('[NY,A][NY,B]', Read('US_Counties:NY/A;US_Counties:NY/B', 'NY,X:NY,Y'),
               'our list wins over the pair');
   CheckEquals('', Read('', ''), 'neither field');
   CheckEquals('', problem, 'and that is no problem');
   CheckEquals('', Read('', 'NY,Kings'), 'one county is no pair');
   CheckTrue(problem <> '', 'and is reported');
   CheckEquals('', Read('', 'NY,Kings:NY,kings'), 'nor is one twice');
   CheckTrue(problem <> '', 'reported');
   CheckEquals('', Read('', 'NY,A:NY,B:NY,C'), 'the standard field holds two');
   CheckTrue(problem <> '', 'reported');
   CheckEquals('', Read('', 'Kings:Queens'), 'no state');
   CheckTrue(problem <> '', 'reported');
   CheckEquals('', Read('US_Counties:NY/A;NZ_Regions:Northland', 'NY,A:NY,B'),
               'a list that is not counties is not replaced by the pair');
   CheckTrue(Pos('NZ_Regions:Northland', problem) > 0, 'reported by name: ' + problem);
end;

(* A county that several places lie in cannot be led back, and is reported at import.
  Hawaii's, which hold its districts, are the only ones; CHO of North Carolina has no
  name, because the sponsor's spelling is no county (nc_cty.dom). A new county file
  cannot add one unseen. *)
procedure TCountyLegsTests.Test_EveryPartysCountyLeadsBackToItsPlace;
var
   parties: TContestIdentityList;
   places: THostAreaPlaces;
   handle: TContestHandle;
   byCounty: TStringList;
   savedDomDir, county, shared: string;
   place: ContestExchange;
   p, i, maxUnits, checked: integer;
begin
   BeginTest('Test_EveryPartysCountyLeadsBackToItsPlace');
   savedDomDir := ShippedDomDirOverride;
   ShippedDomDirOverride := ShippedDomDir;
   places := THostAreaPlaces.Create;
   byCounty := TStringList.Create;
   shared := '';
   checked := 0;
   try
      parties := ContestsToWalk;
      for p := 0 to High(parties) do
         begin
         if (not (parties[p] is TContestStateQSOPartyBase)) or (not parties[p].WritesADIFCounty) then
            begin
            Continue;
            end;
         CheckTrue(ContestRoverPlaces(parties[p], places, maxUnits),
                   ContestWho(parties[p]) + ' lists its places');
         handle := HandleOf(parties[p]);
         byCounty.Clear;
         for i := 0 to places.Keys.Count - 1 do
            begin
            place := Default(ContestExchange);
            place.ceContest := handle;
            place.QTHString := ShortString(places.Keys[i]);
            place.DomesticQTH := place.QTHString;
            county := RecordWorkedADIFCounty(place);
            if ContestId(handle) = 'HI-QSO-PARTY' then
               begin
               Continue;
               end;
            if (county = '') and (places.Keys[i] <> 'CHO') then
               begin
               shared := shared + ContestWho(parties[p]) + ' ' + string(places.Keys[i]) + ' has none; ';
               Continue;
               end;
            Inc(checked);
            if (county <> '') and (byCounty.IndexOf(AnsiString(county)) >= 0) then
               begin
               shared := shared + ContestWho(parties[p]) + ' ' + county + '; ';
               end;
            byCounty.Add(AnsiString(county));
            end;
         end;
      CheckTrue(checked > 1000, IntToStr(checked) + ' places were asked');
      CheckEquals('', shared, 'every county is one place');
   finally
      byCounty.Free;
      places.Free;
      ShippedDomDirOverride := savedDomDir;
   end;
end;

procedure TCountyLegsTests.NewStore(const aName: string);
begin
   LogStoreClose;
   FTrw := FDir + aName + '.trw';
   DeleteFile(LogDatabaseFileName(FTrw));
   DeleteFile(LogDatabaseFileName(FTrw) + '-wal');
   DeleteFile(LogDatabaseFileName(FTrw) + '-shm');
   SetCharBuffer(TR4W_LOG_FILENAME, FTrw);
   SetCharBuffer(TR4W_LOG_PATH_NAME, FDir);
end;

(* Only the files this suite made, in its own folder. *)
procedure TCountyLegsTests.EmptyFolder;
var
   found: TSearchRec;
begin
   if FindFirst(FDir + '*', faAnyFile, found) = 0 then
      begin
      repeat
         if (found.Attr and faDirectory) = 0 then
            begin
            DeleteFile(FDir + found.Name);
            end;
      until FindNext(found) <> 0;
      FindClose(found);
      end;
   RemoveDir(FDir);
end;

(* The ADIF export of the open log, without its header. *)
function TCountyLegsTests.Exported: string;
var
   lines: TStringList;
begin
   PostUnit.ExportToADIF;
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(LogExportFileName(FTrw, lekADIF)));
      Result := lines.Text;
   finally
      lines.Free;
   end;
   Delete(Result, 1, Pos('<EOH>', UpperCase(Result)) + 4);
   Result := Trim(Result);
end;

procedure TCountyLegsTests.Test_TheRoundTrip;
var
   savedLogName, savedLogPath, savedCall, savedState, savedDomDir: string;
   savedSilent, savedInHost, savedCounties, savedRST: boolean;
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedList: TSortedStringList;
   n: integer;

   procedure Session(const aContestId, aDomFile, aState: string; aInState: boolean);
   var
      handle: TContestHandle;
   begin
      CheckTrue(FindContestById(aContestId, handle), aContestId + ' is registered');
      Contest := handle;
      Settings.My.State := aState;
      StationInHostState := aInState;
      MultipliersIsCounties := not aInState;
      DomQTHTable.Free;
      DomQTHTable := TDomQTHTable.Create;
      mo.DomList.Free;
      mo.DomList := TSortedStringList.Create;
      CheckTrue(DomQTHTable.LoadInDomQTHFile(IncludeTrailingPathDelimiter(ShippedDomDir) + aDomFile),
                aDomFile + ' loads');
      ReleaseActiveContest;
      ActiveContest(Contest);
   end;

   procedure Log(const aCall, aId, aRover, aWorked: string);
   var
      rx: ContestExchange;
   begin
      Inc(n);
      rx := Default(ContestExchange);
      rx.ceRecordKind := rkQSO;
      rx.Callsign := CallString(aCall);
      rx.Mode := CW;
      rx.ExtMode := eCW;
      rx.Band := Band20;
      rx.id := ShortString(aId);
      rx.ceContest := Contest;
      rx.ceComputerID := Settings.Computer.Id;
      SetCharBuffer(rx.ceOperator, Settings.My.Call);   (* every contact has one: issue 184 *)
      rx.ceQSOID1 := 9300 + n;
      rx.ceQSOID2 := 9400 + n;
      rx.ceRoverQTH := ShortString(aRover);
      rx.tSysTime.qtYear := 27;
      rx.tSysTime.qtMonth := 10;
      rx.tSysTime.qtDay := 17;
      rx.tSysTime.qtHour := 18;
      rx.tSysTime.qtMinute := 5;
      rx.Frequency := 14030000;
      rx.RSTSent := 599;
      rx.RSTReceived := 599;
      rx.QTHString := ShortString(aWorked);
      rx.QTH.CountryID := 'K';
      CheckTrue(FoundDomesticQTH(rx), aWorked + ' is known');
      rx.ExchString := ShortString('599 ' + aWorked);
      CheckTrue(LogStoreAppendQSO(rx), aCall + ' ' + aWorked + ' is logged');
   end;

   procedure Rove(const aPlaces: string);
   var
      units: TStringList;
   begin
      units := TStringList.Create;
      try
         if SplitRoverUnitsText(aPlaces, units) then
            begin
            RoverState.SetUnits(units);
            end
         else
            begin
            RoverState.TurnOff;
            end;
      finally
         units.Free;
      end;
   end;

   (* Each row of the open log: call, where we were, what was received, and its contact
     (a number for each set). What was sent is not here: a logged row keeps the contest's
     canonical text and an imported one its file's. *)
   function Rows: string;
   var
      rx: ContestExchange;
      facts: TQsoMyFacts;
      sent: AnsiString;
      sets: TStringList;
      k: integer;
   begin
      Result := '';
      sets := TStringList.Create;
      CheckTrue(LogSourceOpen, 'the log opens');
      try
         LogSourceRewind;
         while LogSourceNext(rx, facts, sent) do
            begin
            k := sets.IndexOf(LogSourceLastQsoSetId);
            if k < 0 then
               begin
               k := sets.Add(LogSourceLastQsoSetId);
               end;
            Result := Result + string(rx.Callsign) + ' ' + string(rx.ceRoverQTH) + ' ' +
                      string(facts.SentUnit) + ' ' + string(facts.State) + ' ' +
                      string(facts.County) + ' ' + string(facts.RoverPlaces) + ' > ' +
                      string(rx.QTHString) + ' ' + string(rx.DomesticQTH) + ' ' +
                      string(rx.DomMultQTH) + ' (' +
                      ExchangeFromSRXString(string(rx.ExchString), rx.RSTReceived) + ') #' + IntToStr(k) + ' | ';
            end;
      finally
         LogSourceClose;
         sets.Free;
      end;
   end;

   (* As MainUnit.ImportFromADIF reads and collects a record. *)
   procedure Import(const aText: string);
   var
      lines: TStringList;
      rx: ContestExchange;
      facts: TQsoMyFacts;
      sent: AnsiString;
      qsos: TRoverLegs;
      factsOf: TQsoMyFactsArray;
      sentOf: TSentExchangeArray;
      problem, failure: string;
      pending: TLogQsoAppends;
      i, k, failedAt: integer;
   begin
      lines := TStringList.Create;
      pending := TLogQsoAppends.Create;
      try
         lines.Text := AnsiString(aText);
         for i := 0 to lines.Count - 1 do
            begin
            rx.Clear;
            rx.ceContest := Contest;
            CheckTrue(ParseADIFRecord(string(lines[i]), rx, facts, sent), 'the record is read');
            ExpandImportedCounties(string(lines[i]), rx, facts, sent, qsos, factsOf, sentOf, problem);
            CheckEquals('', problem, 'its counties are used: ' + string(lines[i]));
            for k := 0 to High(qsos) do
               begin
               pending.Add(qsos[k], factsOf[k], sentOf[k]);
               end;
            end;
         CheckTrue(LogStoreAppendQSOs(pending, failedAt, failure), 'the rows are written: ' + failure);
      finally
         pending.Free;
         lines.Free;
      end;
   end;

   (* What each row of the open log says it sent. *)
   function SentTexts: string;
   var
      rx: ContestExchange;
      facts: TQsoMyFacts;
      sent: AnsiString;
   begin
      Result := '';
      CheckTrue(LogSourceOpen, 'the log opens');
      try
         LogSourceRewind;
         while LogSourceNext(rx, facts, sent) do
            begin
            Result := Result + '[' + string(sent) + ']';
            end;
      finally
         LogSourceClose;
      end;
   end;

   procedure GoRound(const aWhat: string);
   var
      before, after, first, second: string;
   begin
      before := Rows;
      first := Exported;
      NewStore('back');
      Import(first);
      after := Rows;
      second := Exported;
      CheckEquals(before, after, aWhat + ': the same rows');
      CheckEquals(first, second, aWhat + ': the same file');
   end;

begin
   BeginTest('Test_TheRoundTrip');
   LogStoreClose;
   FDir := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_countylegs_' +
           IntToStr(GetProcessID) + PathDelim;
   ForceDirectories(FDir);
   savedLogName := CharBufferText(TR4W_LOG_FILENAME);
   savedLogPath := CharBufferText(TR4W_LOG_PATH_NAME);
   savedSilent := tSilentExport;
   savedCall := Settings.My.Call;
   savedState := Settings.My.State;
   savedContest := Contest;
   savedInHost := StationInHostState;
   savedCounties := MultipliersIsCounties;
   savedRST := ExchangeInformation.RST;
   savedDomDir := ShippedDomDirOverride;
   savedTable := DomQTHTable;
   savedList := mo.DomList;
   DomQTHTable := nil;
   mo.DomList := nil;
   n := 0;
   try
      ShippedDomDirOverride := ShippedDomDir;
      tSilentExport := True;
      ExchangeInformation.RST := True;
      Settings.My.Call := 'NY4I';

      (* OUTSIDE THE STATE: a county line of two, one of three, and one county. *)
      Session('NY-QSO-PARTY', 'newyork_cty.dom', 'FL', False);
      NewStore('two');
      Log('W2AW', '10000000000000000000000000000001', '', 'CAT');
      Log('W2AW', '10000000000000000000000000000001', '', 'CAY');
      Log('W1AW', '10000000000000000000000000000002', '', 'KIN');
      GoRound('two counties');

      Session('IL-QSO-PARTY', 'illinois_cty.dom', 'FL', False);
      NewStore('three');
      Log('W9AW', '10000000000000000000000000000003', '', 'ADAM');
      Log('W9AW', '10000000000000000000000000000003', '', 'BROW');
      Log('W9AW', '10000000000000000000000000000003', '', 'PIKE');
      GoRound('three counties');

      (* A ROVER ON A BOUNDARY, to a station on a county line: four rows. *)
      Session('NY-QSO-PARTY', 'newyork.dom', 'KIN', True);
      NewStore('rover');
      Rove('KIN QUE');
      Log('W2AW', '10000000000000000000000000000004', 'KIN', 'CAT');
      Log('W2AW', '10000000000000000000000000000004', 'KIN', 'CAY');
      Log('W2AW', '10000000000000000000000000000004', 'QUE', 'CAT');
      Log('W2AW', '10000000000000000000000000000004', 'QUE', 'CAY');
      Rove('');
      GoRound('a rover on a boundary');
      CheckEquals('[599 KIN][599 KIN][599 QUE][599 QUE]', SentTexts,
                  'each row sent the place it was sent from');
   finally
      RoverState.TurnOff;
      LogStoreClose;
      SetCharBuffer(TR4W_LOG_FILENAME, savedLogName);
      SetCharBuffer(TR4W_LOG_PATH_NAME, savedLogPath);
      tSilentExport := savedSilent;
      Settings.My.Call := savedCall;
      Settings.My.State := savedState;
      StationInHostState := savedInHost;
      ExchangeInformation.RST := savedRST;
      MultipliersIsCounties := savedCounties;
      ShippedDomDirOverride := savedDomDir;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      mo.DomList.Free;
      mo.DomList := savedList;
      Contest := savedContest;
      ReleaseActiveContest;
      EmptyFolder;
   end;
end;

procedure TCountyLegsTests.Test_AListThatCannotBeUsedIsReported;
var
   savedDomDir: string;
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedList: TSortedStringList;
   savedCounties: boolean;
   handle: TContestHandle;
   problem: string;
   goodWorked, goodOurs: string;
   qsos: TRoverLegs;
   factsOf: TQsoMyFactsArray;
   sentOf: TSentExchangeArray;

   (* The QTHs of the rows a W2AW record becomes. *)
   function QTHs(const aQTH, aFields: string): string;
   var
      rx: ContestExchange;
      i: integer;
   begin
      rx.Clear;
      rx.ceContest := Contest;
      rx.Callsign := 'W2AW';
      rx.RSTReceived := 599;
      rx.QTHString := ShortString(aQTH);
      if aQTH <> '' then
         begin
         FoundDomesticQTH(rx);
         end;
      ExpandImportedCounties('<CALL:4>W2AW ' + aFields + '<EOR>', rx, NotCapturedMyFacts,
                             '599 FL', qsos, factsOf, sentOf, problem);
      Result := '';
      for i := 0 to High(qsos) do
         begin
         Result := Result + '[' + string(qsos[i].QTHString) + ']';
         end;
   end;

begin
   BeginTest('Test_AListThatCannotBeUsedIsReported');
   savedDomDir := ShippedDomDirOverride;
   savedContest := Contest;
   savedTable := DomQTHTable;
   savedList := mo.DomList;
   savedCounties := MultipliersIsCounties;
   DomQTHTable := TDomQTHTable.Create;
   mo.DomList := TSortedStringList.Create;
   try
      ShippedDomDirOverride := ShippedDomDir;
      MultipliersIsCounties := True;
      CheckTrue(FindContestById('NY-QSO-PARTY', handle), 'New York is registered');
      Contest := handle;
      CheckTrue(DomQTHTable.LoadInDomQTHFile(IncludeTrailingPathDelimiter(ShippedDomDir) +
                                             'newyork_cty.dom'), 'its counties load');

      (* USED. *)
      CheckEquals('[CAT][CAY]', QTHs('', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA')),
                  'another program''s record, with no QTH');
      CheckEquals('', problem, 'no problem');
      CheckTrue((qsos[0].id <> '') and (qsos[0].id = qsos[1].id), 'and one id, so one contact');
      CheckEquals('Cat', string(qsos[0].DomesticQTH), 'the first row''s county is resolved');
      CheckEquals('[CAT][CAY]', QTHs('Olean', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA')),
                  'a town is no place of the party, and gives way');
      CheckEquals('[CAY][CAT]', QTHs('CAY', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA')),
                  'the record''s own county stays the first');

      (* NOT USED: one QSO as the record has it, and a reason. *)
      CheckEquals('[CAT]', QTHs('CAT', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:FL,PINELLAS')),
                  'a county of another state');
      CheckTrue(Pos('FL,PINELLAS', problem) > 0, 'named: ' + problem);
      CheckEquals('[KIN]', QTHs('KIN', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA')),
                  'a record that says it was in neither');
      CheckTrue(Pos('KIN', problem) > 0, 'named: ' + problem);
      CheckEquals('[CAT]', QTHs('CAT', EmitADIFField(ADIF_APP_COUNTIES_ALT,
                     'US_Counties:NY/CATTARAUGUS;US_Counties:NY/CAYUGA;US_Counties:NY/KINGS')),
                  'more than the sponsor allows');
      CheckTrue(problem <> '', 'reported: ' + problem);
      CheckEquals('[CAT]', QTHs('CAT', EmitADIFField('MY_USACA_COUNTIES', 'NY,KINGS')),
                  'one county of ours');
      CheckTrue(problem <> '', 'reported: ' + problem);
      CheckEquals('', string(qsos[0].ceRoverQTH), 'and we were not roving');

      (* ONE GOOD LIST AND ONE BAD ONE IS STILL ONE QSO, whichever is bad: the import
        reports it as one. *)
      goodWorked := EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA');
      goodOurs := EmitADIFField('MY_USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA');
      CheckEquals('[CAT][CAY][CAT][CAY]', QTHs('CAT', goodWorked + goodOurs),
                  'both good: two counties from two places');
      CheckEquals('', problem, 'both good: no problem');
      CheckEquals('[CAT]', QTHs('CAT', goodWorked +
                     EmitADIFField('MY_USACA_COUNTIES', 'NY,KINGS:FL,PINELLAS')),
                  'theirs good, a county of ours unknown');
      CheckTrue(Pos('FL,PINELLAS', problem) > 0, 'named: ' + problem);
      CheckEquals('[CAT]', QTHs('CAT', goodWorked + EmitADIFField('MY_USACA_COUNTIES', 'NY,KINGS')),
                  'theirs good, ours malformed');
      CheckTrue(problem <> '', 'reported: ' + problem);
      CheckEquals('[OLEAN]', UpperCase(QTHs('Olean', goodWorked +
                     EmitADIFField('MY_USACA_COUNTIES', 'NY,KINGS'))),
                  'and the record''s own QTH is as it was read');
      CheckEquals('[CAT]', QTHs('CAT', goodOurs +
                     EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:FL,PINELLAS')),
                  'ours good, theirs unknown');
      CheckTrue(Pos('FL,PINELLAS', problem) > 0, 'named: ' + problem);
      CheckEquals('', string(qsos[0].ceRoverQTH), 'and no place of ours is stamped');
      CheckEquals(1, Length(factsOf), 'one station');
      CheckEquals(1, Length(sentOf), 'one sent exchange');

      (* HAWAII'S COUNTIES HOLD SEVERAL DISTRICTS. *)
      CheckTrue(FindContestById('HI-QSO-PARTY', handle), 'Hawaii is registered');
      Contest := handle;
      DomQTHTable.Free;
      DomQTHTable := TDomQTHTable.Create;
      CheckTrue(DomQTHTable.LoadInDomQTHFile(IncludeTrailingPathDelimiter(ShippedDomDir) +
                ContestIdentity(handle).DomesticFileName + '.dom'), 'its districts load');
      CheckEquals('[HIL]', QTHs('HIL', EmitADIFField('USACA_COUNTIES', 'HI,HAWAII:HI,MAUI')),
                  'which district of Maui is not known');
      CheckTrue(Pos('HI,MAUI', problem) > 0, 'named: ' + problem);

      (* A CONTEST WITH NO COUNTIES LEAVES THE FIELDS ALONE. *)
      Contest := ContestHandleOf(NAQSOCW);
      CheckEquals('[NY]', QTHs('NY', EmitADIFField('USACA_COUNTIES', 'NY,CATTARAUGUS:NY,CAYUGA')),
                  'one QSO');
      CheckEquals('', problem, 'and nothing to report');
   finally
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      mo.DomList.Free;
      mo.DomList := savedList;
      MultipliersIsCounties := savedCounties;
      ShippedDomDirOverride := savedDomDir;
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

procedure TCountyLegsTests.RunAllTests;
begin
   Test_TheFieldsAreRead;
   Test_EveryPartysCountyLeadsBackToItsPlace;
   Test_TheRoundTrip;
   Test_AListThatCannotBeUsedIsReported;
end;

end.
