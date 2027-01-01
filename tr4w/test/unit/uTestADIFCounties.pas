(*
 Copyright Thomas M. Schaefer, NY4I (c) 2027.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)

(* THE ADIF COUNTY TABLE (uADIFCounties, issue 342), and what TR4W can export
  checked against it.

  ADIF LISTS ALASKA'S COUNTIES ONLY, and no contest here writes an Alaska
  county. So the walk below can NOT say that a US or Hawaii county NAME is a
  real county -- nothing in ADIF can. What it does say, for every county of
  every party that writes CNTY: TR4W's ADIF routine accepts it (the state is
  one of the entity's, the name has no list separator) and the table does not
  refuse it. The day a regenerated table lists 291 or 110, the walk checks the
  names by itself. *)
unit uTestADIFCounties;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TADIFCountiesTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_TheTableIsInItsSearchOrder;
      procedure Test_AlaskaIsListedAndOtherEntitiesAreNot;
      procedure Test_ASpellingDiffersOnlyInCase;
      procedure Test_EveryCountyAPartyCanWriteIsNotRefused;
      procedure Test_TheUnitedStatesNamesAreFIPS;
   end;

implementation

uses
   SysUtils, Classes,
   VC,                          (* ContestExchange *)
   uADIFCounties,
   uADIF,                       (* ADIFSecondarySubdivision *)
   PostUnit,                    (* RecordWorkedADIFCounty *)
   uContestBase,
   uContestStateQSOPartyBase,   (* TContestStateQSOPartyBase *)
   uDomFileKeys,                (* DomFileLineKey *)
   uAppPaths,                   (* ShippedDomDirOverride *)
   uTestContestObjects,         (* ShippedDomDir *)
   uTestRegisteredContests,     (* ContestsToWalk, ContestWho, HandleOf *)
   uContestRegistry;            (* TContestIdentityList *)

(* THE FIPS 6-4 NAMES (NY4I, issue 342): the order the search needs, and the
  sponsors' other spellings. *)
procedure TADIFCountiesTests.Test_TheUnitedStatesNamesAreFIPS;
var
   i: integer;
   found: string;

   procedure Named(const aState, aName, aExpected: string);
   var
      written: string;
   begin
      CheckTrue(ADIFSecondarySubdivision(291, '', aState + ',' + aName, written),
                aState + ',' + aName);
      CheckEquals(aState + ',' + aExpected, written, aState + ',' + aName);
   end;

begin
   BeginTest('Test_TheUnitedStatesNamesAreFIPS');
   for i := Low(US_COUNTY_ROWS) to High(US_COUNTY_ROWS) do
      begin
      if (not USCountyFIPSName(US_COUNTY_ROWS[i].State, UpperCase(US_COUNTY_ROWS[i].Name), found)) or
         (found <> US_COUNTY_ROWS[i].Name) then
         begin
         CheckEquals(US_COUNTY_ROWS[i].Name, found, US_COUNTY_ROWS[i].State);
         end;
      end;
   CheckTrue(Length(US_COUNTY_ROWS) > 3100, 'the whole country');
   Named('IL', 'DeWitt', 'De Witt');
   Named('IL', 'JODAVIESS', 'Jo Daviess');
   Named('IN', 'St Joseph', 'St. Joseph');
   Named('IN', 'Saint Joseph', 'St. Joseph');
   Named('MO', 'Ste.Genevieve', 'Ste. Genevieve');
   Named('MO', 'Sainte Genevieve', 'Ste. Genevieve');
   Named('MO', 'St.Louis County', 'St. Louis');
   Named('MO', 'St.Louis City', 'St. Louis (city)');
   Named('NE', 'Scottsbluff', 'Scotts Bluff');
   Named('VA', 'Fairfax', 'Fairfax');
   Named('VA', 'Fairfax City', 'Fairfax (city)');
   Named('VA', 'Bristol', 'Bristol (city)');
   Named('VA', 'James City', 'James City');
   Named('LA', 'St John the Baptist', 'St. John the Baptist');
   Named('FL', 'PINELLAS', 'Pinellas');
   Named('MT', 'Lewis & Clark', 'Lewis and Clark');
   Named('FL', 'Miami-Dade', 'Miami-Dade');
   (* In no list: written as it came. *)
   Named('FL', 'NO SUCH PLACE', 'No Such Place');
   CheckFalse(USCountyFIPSName('FL', '', found), 'empty');
   CheckFalse(USCountyFIPSName('ZZ', 'Lake', found), 'no such state');
   CheckFalse(USCountyFIPSName('FL', 'Pinel', found), 'a prefix of one');
end;

procedure TADIFCountiesTests.RunAllTests;
begin
   Test_TheTableIsInItsSearchOrder;
   Test_AlaskaIsListedAndOtherEntitiesAreNot;
   Test_ASpellingDiffersOnlyInCase;
   Test_EveryCountyAPartyCanWriteIsNotRefused;
   Test_TheUnitedStatesNamesAreFIPS;
end;

procedure TADIFCountiesTests.Test_TheTableIsInItsSearchOrder;
var
   i: integer;
   spelled: string;
begin
   BeginTest('Test_TheTableIsInItsSearchOrder');
   CheckEquals('3.1.8', ADIF_COUNTY_ADIF_VERSION, 'the ADIF version the export declares');
   for i := 0 to High(ADIF_COUNTY_ROWS) do
      begin
      if i > 0 then
         begin
         CheckTrue((ADIF_COUNTY_ROWS[i].DXCC > ADIF_COUNTY_ROWS[i - 1].DXCC) or
                   ((ADIF_COUNTY_ROWS[i].DXCC = ADIF_COUNTY_ROWS[i - 1].DXCC) and
                    (UpperCase(ADIF_COUNTY_ROWS[i].Code) >
                     UpperCase(ADIF_COUNTY_ROWS[i - 1].Code))),
                   'ascending at ' + ADIF_COUNTY_ROWS[i].Code);
         end;
      CheckTrue(ADIFCountySpelling(ADIF_COUNTY_ROWS[i].DXCC,
                                   LowerCase(ADIF_COUNTY_ROWS[i].Code), spelled),
                'found: ' + ADIF_COUNTY_ROWS[i].Code);
      CheckEquals(ADIF_COUNTY_ROWS[i].Code, spelled, 'and spelled as ADIF does');
      end;
end;

procedure TADIFCountiesTests.Test_AlaskaIsListedAndOtherEntitiesAreNot;
begin
   BeginTest('Test_AlaskaIsListedAndOtherEntitiesAreNot');
   CheckEquals(58, Length(ADIF_COUNTY_ROWS), 'the rows of ADIF 3.1.8');
   CheckTrue(ADIFCountiesAreListed(6), 'Alaska');
   CheckFalse(ADIFCountiesAreListed(291), 'United States: no list');
   CheckFalse(ADIFCountiesAreListed(110), 'Hawaii: no list');
   CheckFalse(ADIFCountiesAreListed(0), 'unknown');
   CheckFalse(ADIFCountiesAreListed(339), 'Japan: not in the source');
   CheckTrue(ADIFCountyVerdict(6, 'AK,Nome') = acvValid, 'a county');
   CheckTrue(ADIFCountyVerdict(6, 'AK,Angoon') = acvValid, 'a deleted one is still listed');
   CheckTrue(ADIFCountyVerdict(6, 'AK,Nowhere') = acvInvalid, 'not a county');
   CheckTrue(ADIFCountyVerdict(6, 'Nome') = acvInvalid, 'a CNTY value holds the state');
   CheckTrue(ADIFCountyVerdict(6, 'AK,Nom') = acvInvalid, 'a prefix of one');
   CheckTrue(ADIFCountyVerdict(6, 'AK,Yukon-Koyukuk ') = acvInvalid, 'no trimming');
   CheckTrue(ADIFCountyVerdict(6, '') = acvInvalid, 'empty');
   CheckTrue(ADIFCountyVerdict(291, 'FL,Pinellas') = acvNotListed, 'no answer, not a yes');
end;

procedure TADIFCountiesTests.Test_ASpellingDiffersOnlyInCase;
var
   spelled: string;
begin
   BeginTest('Test_ASpellingDiffersOnlyInCase');
   CheckTrue(ADIFCountySpelling(6, 'ak,lake AND peninsula', spelled), 'case is ignored');
   CheckEquals('AK,Lake and Peninsula', spelled, 'ADIF''s own');
   CheckFalse(ADIFCountySpelling(6, 'AK,Lake & Peninsula', spelled), 'another spelling');
   CheckEquals('', spelled, 'nothing to write');
   CheckFalse(ADIFCountySpelling(291, 'FL,Pinellas', spelled), 'no list');
end;

(* The CNTY is asked of the export's own rule (PostUnit.RecordWorkedADIFCounty
  over ADIFCountyOfQSO) for every key of the party's county file, then passed
  through the routine that writes it. *)
procedure TADIFCountiesTests.Test_EveryCountyAPartyCanWriteIsNotRefused;
var
   parties: TContestIdentityList;
   party: TContestBase;
   lines, refused: TStringList;
   savedDomDir, key, county, state, written: string;
   i, p, dxcc, unlisted, listed, hawaii: integer;
   rec: ContestExchange;
   comma: integer;
   fips: string;
begin
   BeginTest('Test_EveryCountyAPartyCanWriteIsNotRefused');
   parties := ContestsToWalk;
   savedDomDir := ShippedDomDirOverride;
   ShippedDomDirOverride := ShippedDomDir;
   lines := TStringList.Create;
   refused := TStringList.Create;
   unlisted := 0;
   listed := 0;
   hawaii := 0;
   try
      for p := 0 to High(parties) do
         begin
         party := parties[p];
         if not (party is TContestStateQSOPartyBase) then
            begin
            Continue;
            end;
         if not party.WritesADIFCounty then
            begin
            Continue;
            end;
         lines.LoadFromFile(AnsiString(IncludeTrailingPathDelimiter(ShippedDomDir) +
                                       party.DomesticFileName + '.dom'));
         for i := 0 to lines.Count - 1 do
            begin
            key := DomFileLineKey(string(lines[i]));
            if key = '' then
               begin
               Continue;
               end;
            rec := Default(ContestExchange);
            rec.ceContest := HandleOf(party);
            rec.QTHString := ShortString(key);
            rec.DomesticQTH := rec.QTHString;
            county := RecordWorkedADIFCounty(rec);
            if county = '' then
               begin
               Continue;
               end;
            state := Copy(county, 1, Pos(',', county) - 1);
            if state = 'AK' then
               begin
               dxcc := 6;
               end
            else if state = 'HI' then
               begin
               dxcc := 110;
               end
            else
               begin
               dxcc := 291;
               end;
            if not ADIFSecondarySubdivision(dxcc, '', county, written) then
               begin
               refused.Add(AnsiString(ContestWho(party) + ': ' + key + ' not written: ' + county));
               Continue;
               end;
            case ADIFCountyVerdict(dxcc, written) of
               acvValid:
                  begin
                  Inc(listed);
                  end;
               acvNotListed:
                  begin
                  Inc(unlisted);
                  comma := Pos(',', written);
                  if (not USCountyFIPSName(Copy(written, 1, comma - 1),
                                           Copy(written, comma + 1, MaxInt), fips)) or
                     (fips <> Copy(written, comma + 1, MaxInt)) then
                     begin
                     refused.Add(AnsiString(ContestWho(party) + ': ' + key +
                                            ' not as FIPS names it: ' + written));
                     end;
                  if dxcc = 110 then
                     begin
                     Inc(hawaii);
                     end;
                  end;
               acvInvalid:
                  begin
                  refused.Add(AnsiString(ContestWho(party) + ': ' + key + ' not in ADIF: ' +
                                         written));
                  end;
               end;
            end;
         end;
      (* No mismatches to pin: any is new. *)
      CheckEquals('', Trim(string(refused.Text)), 'counties ADIF or TR4W refuse');
      CheckEquals(0, listed, 'no party writes a county ADIF lists (Alaska)');
      CheckTrue(unlisted > 2000, 'county keys walked: ' + IntToStr(unlisted));
      CheckTrue(hawaii > 0, 'Hawaii''s were walked');
   finally
      refused.Free;
      lines.Free;
      ShippedDomDirOverride := savedDomDir;
   end;
end;

end.
