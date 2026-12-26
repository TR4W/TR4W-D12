unit uCountyLegs;
{$I tr4w.inc}

(* THE SEVERAL QSOs OF ONE CONTACT WITH SEVERAL COUNTIES -- made for a typed
  exchange (MainUnit.TEntryLegs, issue 85) and for an imported ADIF record
  (issue 541), by one routine.

  The export writes such a contact as ONE record (issue 338): CNTY / MY_CNTY hold the
  first county, USACA_COUNTIES / MY_USACA_COUNTIES both when a side has exactly two,
  and TR4W's own lists (uADIF.ADIF_APP_COUNTIES_ALT, ADIF_APP_MY_COUNTIES_ALT) all of
  them. ExpandImportedCounties reads the lists back into the rows they came from: a row
  for each county of the other station, and those again for each place of ours.

  TR4W's list wins over the standard field, which holds two at the most. A file names
  ADIF counties and the log keeps the party's own abbreviations, so each one is looked
  up by the export's rule turned around: the place of the party whose ADIF county it is.
  NOTHING IS GUESSED. A list that is malformed, names a county the party has not, or one
  that several of its places lie in (Hawaii's districts), or contradicts the rest of the
  record is reported, and the record stays the one QSO its other fields describe.

  Main thread only: the domestic table and the open contest are the program's. *)

interface

uses
   VC,
   uADIF,         (* TADIFCountyList, TQsoMyFactsArray, TSentExchangeArray *)
   uQsoMyFacts,
   uRoverState;   (* TRoverLegs *)

(* ONE LEG'S EXCHANGE TEXT, for its own SRX_STRING (issue 889). What leads is what was
  sent: the serial number where the exchange carries one, else the report -- the
  contest's answer, TContestBase.PerQSOExchangeLeadsWithSerial. *)
function PerQSOExchString(aLeadsWithSerial: boolean; const RXData: ContestExchange): string;

(* aLeg AGAIN, WITH aCounty RECEIVED: its QTH and prefix key resolved anew, its own
  exchange text, and no dupe of the leg before it. *)
function CountyLegOf(const aLeg: ContestExchange; const aCounty: string;
                     aLeadsWithSerial: boolean): ContestExchange;

(* THE COUNTIES A FIELD NAMES, each 'ST,County', a repeat dropped. aList is TR4W's own
  form ('US_Counties:NY/KINGS;US_Counties:NY/QUEENS'), aPair the standard one
  ('NY,KINGS:NY,QUEENS'), read only when aList is empty. False when both are empty, or
  with the reason in aProblem when the field is not two counties or more. *)
function ReadADIFCounties(const aList, aPair: string; out aCounties: TADIFCountyList;
                          out aProblem: string): boolean;

(* THE ROWS OF ONE IMPORTED RECORD, in the order they were logged; always one at the
  least, which is then the record as it was read. aRecord is its ADIF text. aProblem is
  why a county list was not used, '' for none. *)
procedure ExpandImportedCounties(const aRecord: string; const aQso: ContestExchange;
                                 const aFacts: TQsoMyFacts; const aSent: AnsiString;
                                 out aQsos: TRoverLegs; out aFactsOf: TQsoMyFactsArray;
                                 out aSentOf: TSentExchangeArray; out aProblem: string);

(* WHERE A ROVER'S ROW WAS SENT FROM IS THE CONTACT'S, NOT THE STATION'S: put back after
  aFacts was replaced by this contest's. aPlaces is the row's RoverPlaces from before.
  A row that was not sent while roving is untouched. *)
procedure KeepRoverPlace(const aQso: ContestExchange; const aPlaces: AnsiString;
                         var aFacts: TQsoMyFacts);

implementation

uses
   Classes,
   SysUtils,
   TF,                    (* GetGUID *)
   uContestBase,
   uContestFactory,       (* ActiveContest *)
   uNewContestHostArea,   (* THostAreaPlaces *)
   uRoverSession,         (* ContestRoverPlaces: the party's places, and its limit *)
   LogDupe,               (* FoundDomesticQTH *)
   LogEdit,               (* SetPrefix *)
   PostUnit;              (* RecordWorkedADIFCounty: the export's rule; Contest *)

const
   LIST_PREFIX = 'US_COUNTIES:';

function PerQSOExchString(aLeadsWithSerial: boolean; const RXData: ContestExchange): string;
var
   first: integer;
begin
   first := RXData.RSTReceived;
   if aLeadsWithSerial then
      begin
      first := RXData.NumberReceived;
      end;
   Result := IntToStr(first) + ' ' + string(RXData.QTHString);
end;

function CountyLegOf(const aLeg: ContestExchange; const aCounty: string;
                     aLeadsWithSerial: boolean): ContestExchange;
begin
   Result := aLeg;
   Result.QTHString := ShortString(aCounty);
   FoundDomesticQTH(Result);     (* DomesticQTH and DomMultQTH *)
   (* and the prefix key a contest reads from that QTH (issue 116: the Atlantic
     Canada province of THIS leg) *)
   SetPrefix(Result);
   Result.ExchString := ShortString(PerQSOExchString(aLeadsWithSerial, Result));
   (* A station in another county is a new station and no dupe of the leg before it,
     which shares its call, band and mode. *)
   Result.ceClearDupeSheet := True;
end;

(* 'El_Paso' in some county files is 'El Paso' in ADIF. *)
function SameCounty(const aOne, aOther: string): boolean;
begin
   Result := UnicodeSameText(UnicodeStringReplace(aOne, '_', ' ', [rfReplaceAll]),
                             UnicodeStringReplace(aOther, '_', ' ', [rfReplaceAll]));
end;

function ReadADIFCounties(const aList, aPair: string; out aCounties: TADIFCountyList;
                          out aProblem: string): boolean;
var
   text, entry, county: string;
   between, within: Char;
   at, i: integer;
   known: boolean;
begin
   aCounties := nil;
   aProblem := '';
   Result := False;
   text := Trim(aList);
   between := ';';
   within := '/';
   if text = '' then
      begin
      text := Trim(aPair);
      between := ':';
      within := ',';
      end;
   if text = '' then
      begin
      Exit;
      end;

   text := text + between;
   while text <> '' do
      begin
      at := Pos(between, text);
      entry := Trim(Copy(text, 1, at - 1));
      Delete(text, 1, at);
      if within = '/' then
         begin
         if Pos(LIST_PREFIX, UpperCase(entry)) <> 1 then
            begin
            aProblem := '"' + entry + '" is no US county';
            Exit;
            end;
         Delete(entry, 1, Length(LIST_PREFIX));
         end;
      at := Pos(within, entry);
      county := Trim(Copy(entry, 1, at - 1)) + ',' + Trim(Copy(entry, at + 1, MaxInt));
      if (at = 0) or (Pos(',', county) <> 3) or (Length(county) < 4) then
         begin
         aProblem := '"' + entry + '" is no US county';
         Exit;
         end;
      known := False;
      for i := 0 to High(aCounties) do
         begin
         known := known or SameCounty(aCounties[i], county);
         end;
      if not known then
         begin
         SetLength(aCounties, Length(aCounties) + 1);
         aCounties[High(aCounties)] := county;
         end;
      end;

   Result := Length(aCounties) > 1;
   if not Result then
      begin
      aProblem := '"' + aCounties[0] + '" is one county, and the field is for two';
      end
   else if (within = ',') and (Length(aCounties) > 2) then
      begin
      aProblem := 'the field is for two counties and names ' + IntToStr(Length(aCounties));
      Result := False;
      end;
end;

type
   (* The party that speaks for one record, and its places. *)
   TCountyLookup = class
   private
      FContest: TContestHandle;
      FPlaces: THostAreaPlaces;
      FMaxCounties: integer;
   public
      constructor Create(aRules: TContestBase; aContest: TContestHandle);
      destructor Destroy; override;
      (* The ADIF county of one of the party's places, as the export writes it. *)
      function CountyOf(const aPlace: string): string;
      (* THE PARTY'S PLACES FOR aCounties, in their order, but the one that aFirst (a
        place the record names itself, '' for none) lies in comes first and is aFirst.
        False with the reason in aProblem; what aPlaces holds is then of no use. *)
      function PlacesOf(const aCounties: TADIFCountyList; const aFirst: string;
                        aPlaces: TStrings; out aProblem: string): boolean;
   end;

constructor TCountyLookup.Create(aRules: TContestBase; aContest: TContestHandle);
begin
   inherited Create;
   FContest := aContest;
   FPlaces := THostAreaPlaces.Create;
   ContestRoverPlaces(aRules, FPlaces, FMaxCounties);
end;

destructor TCountyLookup.Destroy;
begin
   FPlaces.Free;
   inherited Destroy;
end;

function TCountyLookup.CountyOf(const aPlace: string): string;
var
   place: ContestExchange;
begin
   place := Default(ContestExchange);
   place.ceContest := FContest;
   place.QTHString := ShortString(UpperCase(Trim(aPlace)));
   place.DomesticQTH := place.QTHString;
   Result := RecordWorkedADIFCounty(place);
end;

function TCountyLookup.PlacesOf(const aCounties: TADIFCountyList; const aFirst: string;
                                aPlaces: TStrings; out aProblem: string): boolean;
var
   firstCounty, found: string;
   i, k, count: integer;
   firstSeen: boolean;
begin
   Result := False;
   aProblem := '';
   aPlaces.Clear;
   if Length(aCounties) > FMaxCounties then
      begin
      aProblem := IntToStr(Length(aCounties)) + ' counties, and the contest allows ' +
                  IntToStr(FMaxCounties);
      Exit;
      end;

   firstCounty := '';
   if aFirst <> '' then
      begin
      firstCounty := CountyOf(aFirst);
      end;
   firstSeen := aFirst = '';
   for i := 0 to High(aCounties) do
      begin
      if (firstCounty <> '') and SameCounty(aCounties[i], firstCounty) then
         begin
         aPlaces.Insert(0, AnsiString(aFirst));
         firstSeen := True;
         Continue;
         end;
      count := 0;
      found := '';
      for k := 0 to FPlaces.Keys.Count - 1 do
         begin
         if SameCounty(aCounties[i], CountyOf(string(FPlaces.Keys[k]))) then
            begin
            Inc(count);
            found := string(FPlaces.Keys[k]);
            end;
         end;
      if count = 0 then
         begin
         aProblem := '"' + aCounties[i] + '" is no county of this contest';
         Exit;
         end;
      if count > 1 then
         begin
         aProblem := '"' + aCounties[i] + '" holds ' + IntToStr(count) +
                     ' of the contest''s places, and the file does not say which';
         Exit;
         end;
      aPlaces.Add(AnsiString(found));
      end;
   if not firstSeen then
      begin
      aProblem := 'the record''s own place, "' + aFirst + '", is not in the list';
      Exit;
      end;
   Result := True;
end;

(* The first word of aText that is one of the party's places in aCounties, or ''. *)
function PlaceNamedIn(aLookup: TCountyLookup; const aText: string;
                      const aCounties: TADIFCountyList): string;
var
   words: TStringList;
   county: string;
   i, k: integer;
begin
   Result := '';
   words := TStringList.Create;
   try
      SplitRoverUnitsText(aText, words);
      for i := 0 to words.Count - 1 do
         begin
         county := aLookup.CountyOf(string(words[i]));
         for k := 0 to High(aCounties) do
            begin
            if (Result = '') and (county <> '') and SameCounty(county, aCounties[k]) then
               begin
               Result := string(words[i]);
               end;
            end;
         end;
   finally
      words.Free;
   end;
end;

(* What was sent from aFirst, as sent from aPlace: the word that is the place. *)
function SentFrom(const aSent: AnsiString; const aFirst, aPlace: string): AnsiString;
begin
   Result := AnsiString(Trim(UnicodeStringReplace(' ' + string(aSent) + ' ', ' ' + aFirst + ' ',
                                           ' ' + aPlace + ' ', [rfIgnoreCase])));
end;

procedure KeepRoverPlace(const aQso: ContestExchange; const aPlaces: AnsiString;
                         var aFacts: TQsoMyFacts);
begin
   if aQso.ceRoverQTH <> '' then
      begin
      ApplyPartyUnitToMyFacts(string(aQso.ceRoverQTH), aFacts);
      aFacts.RoverPlaces := aPlaces;
      end;
end;

procedure ExpandImportedCounties(const aRecord: string; const aQso: ContestExchange;
                                 const aFacts: TQsoMyFacts; const aSent: AnsiString;
                                 out aQsos: TRoverLegs; out aFactsOf: TQsoMyFactsArray;
                                 out aSentOf: TSentExchangeArray; out aProblem: string);
var
   fields: TADIFFieldList;
   rules: TContestBase;
   lookup: TCountyLookup;
   counties: TADIFCountyList;
   worked, places: TStringList;
   rover: TRoverState;
   copies: TRoverLegs;
   first, firstWorked, problem, domestic, key: string;
   leadsWithSerial: boolean;
   i, n: integer;

   function Field(const aName: string): string;
   begin
      Result := ADIFFieldValue(fields, aName);
   end;

begin
   aProblem := '';
   SetLength(aQsos, 1);
   aQsos[0] := aQso;
   SetLength(aFactsOf, 1);
   aFactsOf[0] := aFacts;
   SetLength(aSentOf, 1);
   aSentOf[0] := aSent;

   rules := ContestForRecord(aQso, ActiveContest(Contest));
   if not rules.WritesADIFCounty then
      begin
      Exit;
      end;
   ParseADIFFieldsList(aRecord, fields);
   if (Field(ADIF_APP_COUNTIES_ALT) = '') and (Field('USACA_COUNTIES') = '') and
      (Field(ADIF_APP_MY_COUNTIES_ALT) = '') and (Field('MY_USACA_COUNTIES') = '') then
      begin
      Exit;
      end;

   lookup := TCountyLookup.Create(rules, aQso.ceContest);
   worked := TStringList.Create;
   places := TStringList.Create;
   rover := TRoverState.Create;
   try
      leadsWithSerial := ContestPerQSOExchangeLeadsWithSerial(rules);

      (* BOTH LISTS ARE CHECKED BEFORE A ROW IS MADE: the import says that a record with
        a problem is one QSO, so one bad list leaves the good one unused as well. *)

      (* THE OTHER STATION'S. *)
      if ReadADIFCounties(Field(ADIF_APP_COUNTIES_ALT), Field('USACA_COUNTIES'),
                          counties, problem) then
         begin
         (* The QTH of the record, when the contest knows it; a town's name, as
           another program may write it, names no place and is replaced. *)
         firstWorked := '';
         if DomesticQTHAndKeyOf(string(aQso.QTHString), domestic, key) then
            begin
            firstWorked := UpperCase(Trim(string(aQso.QTHString)));
            end;
         lookup.PlacesOf(counties, firstWorked, worked, problem);
         end;
      aProblem := problem;

      (* OURS. *)
      if ReadADIFCounties(Field(ADIF_APP_MY_COUNTIES_ALT), Field('MY_USACA_COUNTIES'),
                          counties, problem) then
         begin
         first := PlaceNamedIn(lookup, string(aSent), counties);
         lookup.PlacesOf(counties, first, places, problem);
         end;
      if aProblem = '' then
         begin
         aProblem := problem;
         end;

      if aProblem = '' then
         begin
         (* A row for each county of the other station ... *)
         if worked.Count > 0 then
            begin
            if firstWorked = '' then
               begin
               aQsos[0].QTHString := ShortString(worked[0]);
               FoundDomesticQTH(aQsos[0]);
               SetPrefix(aQsos[0]);
               end;
            SetLength(aQsos, worked.Count);
            for i := 1 to worked.Count - 1 do
               begin
               aQsos[i] := CountyLegOf(aQsos[i - 1], string(worked[i]), leadsWithSerial);
               (* As the import keeps an exchange: the report is a field of its own. *)
               aQsos[i].ExchString := ShortString(ExchangeFromSRXString(
                  string(aQsos[i].ExchString), aQsos[i].RSTReceived));
               end;
            end;

         (* ... and those again from each further place of ours. *)
         if places.Count > 0 then
            begin
            for i := 0 to High(aQsos) do
               begin
               aQsos[i].ceRoverQTH := ShortString(places[0]);
               end;
            rover.SetUnits(places);
            copies := RoverBoundaryLegs(aQsos, rover);
            n := Length(aQsos);
            SetLength(aQsos, n + Length(copies));
            for i := 0 to High(copies) do
               begin
               aQsos[n + i] := copies[i];
               end;
            end;
         end;

      if Length(aQsos) > 1 then
         begin
         (* ONE CONTACT: the store files rows with one id as one set. *)
         if aQsos[0].id = '' then
            begin
            aQsos[0].id := ShortString(GetGUID);
            for i := 1 to High(aQsos) do
               begin
               aQsos[i].id := aQsos[0].id;
               end;
            end;
         SetLength(aFactsOf, Length(aQsos));
         SetLength(aSentOf, Length(aQsos));
         for i := 0 to High(aQsos) do
            begin
            aFactsOf[i] := aFacts;
            aSentOf[i] := aSent;
            if rover.Active then
               begin
               KeepRoverPlace(aQsos[i], AnsiString(rover.Joined('/')), aFactsOf[i]);
               aSentOf[i] := SentFrom(aSent, string(places[0]), string(aQsos[i].ceRoverQTH));
               end;
            end;
         end;
   finally
      rover.Free;
      places.Free;
      worked.Free;
      lookup.Free;
   end;
end;

end.
