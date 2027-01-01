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

(* THE TEXT OF AN EDI (REG1TEST) LOG FILE, issue 166.

  PostUnit.ExportToEDIByBand reads the log and writes the file; the CONTEST
  writes the header and each line (TContestBase.EDIHeader and EDIQSORecord).
  The Standard... functions here are what a contest that says nothing gets,
  and the text TR4W has always written. *)
unit uEDIFile;

{$I tr4w.inc}

interface

uses
   VC;

type
   (* WHAT A HEADER MAY SAY, gathered from the settings, the Cabrillo header
     and one pass over the contacts of the band the file is for. *)
   TEDIHeaderFacts = class
   public
      SessionName: string;
      Call: string;
      Grid: string;
      BandText: string;
      Name: string;
      (* Every address line, joined. *)
      AddressLine: string;
      Street: string;
      City: string;
      PostalCode: string;
      Country: string;
      Club: string;
      Section: string;
      Operators: string;
      Soapbox: string;
      (* yyyymmdd, '' for no contact. *)
      FirstDay: string;
      LastDay: string;
      (* The session's contacts on the band, and the lines that will follow. *)
      SessionQSOs: integer;
      Lines: integer;
      (* Summed over the contacts that are no dupes. *)
      ValidQSOs: integer;
      Points: integer;
      NewSquares: integer;
      NewExchanges: integer;
      NewCountries: integer;
      ClaimedScore: integer;
      BestCall: string;
      BestGrid: string;
      BestPoints: integer;
      (* Add one contact of the band. aValid is False for one that is written
        and not claimed. *)
      procedure Add(const aQso: ContestExchange; aValid: boolean);
   end;

function StandardEDIHeader(aFacts: TEDIHeaderFacts): string;
function StandardEDIQSORecord(const aQso: ContestExchange): string;

(* A serial number in three digits, as C's %03d writes it: -1 is '-01'. *)
function EDISerialText(aSerial: integer): string;

(* 'yymmdd;hhmm' *)
function EDIDateAndTime(const aQso: ContestExchange): string;

(* aText where aOn, else the blank field. *)
function EDIFlag(aOn: boolean; const aText: string): string;

implementation

uses
   SysUtils;

procedure TEDIHeaderFacts.Add(const aQso: ContestExchange; aValid: boolean);
var
   day: string;
begin
   Inc(Lines);
   day := UnicodeFormat('20%.2d%.2d%.2d', [aQso.tSysTime.qtYear, aQso.tSysTime.qtMonth,
                                           aQso.tSysTime.qtDay]);
   if (FirstDay = '') or (day < FirstDay) then
      begin
      FirstDay := day;
      end;
   if day > LastDay then
      begin
      LastDay := day;
      end;
   if not aValid then
      begin
      Exit;
      end;
   Inc(ValidQSOs);
   Inc(Points, aQso.QSOPoints);
   if aQso.DomesticMult then
      begin
      Inc(NewSquares);
      end;
   if aQso.PrefixMult then
      begin
      Inc(NewExchanges);
      end;
   if aQso.DXMult then
      begin
      Inc(NewCountries);
      end;
   if aQso.QSOPoints > BestPoints then
      begin
      BestPoints := aQso.QSOPoints;
      BestCall := string(aQso.Callsign);
      BestGrid := UpperCase(string(aQso.QTHString));
      end;
end;

function EDISerialText(aSerial: integer): string;
begin
   Result := UnicodeFormat('%.*d', [3 - Ord(aSerial < 0), aSerial]);
end;

function EDIDateAndTime(const aQso: ContestExchange): string;
begin
   Result := UnicodeFormat('%.2d%.2d%.2d;%.2d%.2d',
                           [aQso.tSysTime.qtYear, aQso.tSysTime.qtMonth,
                            aQso.tSysTime.qtDay, aQso.tSysTime.qtHour,
                            aQso.tSysTime.qtMinute]);
end;

function EDIFlag(aOn: boolean; const aText: string): string;
begin
   Result := '';
   if aOn then
      begin
      Result := aText;
      end;
end;

function StandardEDIHeader(aFacts: TEDIHeaderFacts): string;
begin
   Result := UnicodeFormat('[REG1TEST;1]'#13#10 + 'TName=%s'#13#10 + 'PCall=%s'#13#10 +
                           'PWWLo=%s'#13#10 + 'PBand=%s'#13#10 + 'RName=%s'#13#10 +
                           'PAdr1=%s'#13#10 + 'PSect=%s'#13#10 + '[QSORecords;%d]'#13#10,
                           [aFacts.SessionName, aFacts.Call, aFacts.Grid, aFacts.BandText,
                            aFacts.Name, aFacts.AddressLine, aFacts.Section,
                            aFacts.SessionQSOs]);
end;

function StandardEDIQSORecord(const aQso: ContestExchange): string;
const
   MODE_CODES: array[ModeType] of integer = (2, 7, 1, 0, 0, 6);
begin
   Result := UnicodeFormat('%s;%s;%d;%d;%s;%d;%s;;%s;%d;;%s;%s;%s'#13#10,
                           [EDIDateAndTime(aQso), string(aQso.Callsign),
                            MODE_CODES[aQso.Mode], aQso.RSTSent,
                            EDISerialText(aQso.NumberSent), aQso.RSTReceived,
                            EDISerialText(aQso.NumberReceived), string(aQso.QTHString),
                            aQso.QSOPoints, EDIFlag(aQso.DomesticMult, 'N'),
                            EDIFlag(aQso.DXMult, 'N'), EDIFlag(aQso.ceDupe, 'D')]);
end;

end.
