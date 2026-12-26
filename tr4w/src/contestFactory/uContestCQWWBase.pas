(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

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

(* CQ WORLD WIDE -- CW and SSB.

  SCORING IS BY DISTANCE, EXPRESSED AS CONTINENT AND COUNTRY:

    another continent          3
    same continent, other country, and I am NOT in North America   1
    same continent, other country, and I AM in North America       2
    own country                0

  THE NORTH AMERICA CASE IS THE ONE TO NOTICE. Within North America a
  cross-country contact is worth two rather than one, which is CQ WW's own rule
  and reads like a mistake if you meet it cold. It is not: NA has many countries
  close together, and one point would make the whole continent nearly worthless
  to work.

  OWN COUNTRY SCORES ZERO BUT IS STILL LOGGED, and still counts for
  multipliers -- unlike ARRL DX, where a same-side contact also sets
  InhibitMults. Two contests, two rules, and the difference is easy to lose when
  the arms sit next to each other in one 3,000-line case.

  THE RTTY RUNNING IS A DIFFERENT METHOD (CQWWRTTYQSOPointMethod: same continent
  and different country is 2, with no North America special case) and therefore
  a different class when it is moved. Not folded in here on the grounds that it
  is nearly the same -- "nearly" is where these go wrong. *)
unit uContestCQWWBase;

{$I tr4w.inc}

interface

uses
   VC, uContestBase;

type
   TContestCQWWBase = class(TContestBase)
   protected
      procedure CalculateQSOPoints(var aQso: ContestExchange); override;

      (* THE FLAG SET IS THE FAMILY'S RULE -- both modes run under one set
         of rules, so it is stated once, here (M10 S5). See
         TContestBase.GetFlags. *)
      function GetFlags: TContestFlags; override;

      (* A BREAK IS 60 MINUTES -- the family's rule, both modes (Q60). See
         TContestBase.MinimumOffTimeMinutes. *)
      function GetMinimumOffTimeMinutes: integer; override;

      (* THE 3830SCORES SUMMARY -- Zones, then Countries, the family's form.
         See TContestBase.Summary3830. *)
      function Get3830Summary: T3830SummaryLayout; override;
   public

      function GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                       const aQso: ContestExchange;
                                       const aCtx: TCabrilloQSOContext): string; override;
      function GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                           const aQso: ContestExchange;
                                           const aCtx: TCabrilloQSOContext): string; override;
      function GetADIFSentExchange(const aMy: TMyStationExchange;
                                   const aQso: ContestExchange): string; override;
      (* WHAT WE SEND, IN ORDER -- see TSentExchange. *)
      procedure DescribeSentExchange(aSent: TSentExchange); override;
      procedure ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                const aSession: TADIFImportSession;
                                var aExch: ContestExchange); override;
   public
      (* THE FAMILY'S BANDS -- Q98 S4a (design 8.2v; built with S1 for
         NY4I's CQ WW SSB dry run, 2026-10-22). Sponsor (cqww.com rules:
         1.8, 3.5, 7, 14, 21 and 28 MHz), DXLog's CQWW.txt and WA7BNM
         192/172 agree: 160, 80, 40, 20, 15 and 10 m -- no WARC, no 6 m and
         up. Both runnings share it, so it is stated once, here (a family
         base may: design 8.2v). A QSO on any other band is an automatic
         X-QSO. The MODE is each running's own. *)
      function UsesBand(aBand: BandType): boolean; override;
   public
      (* THE CANONICAL RECEIVED EXCHANGE -- see
         TContestBase.CanonicalReceivedExchange (M9a). *)
      function CanonicalReceivedExchange(const aQso: ContestExchange): string; override;
   public
      (* DOES IT HAVE A DX MULTIPLIER AT THIS STATION? -- see
         TContestBase.HasDXMultiplier (M11 S4 part 2). *)
      function HasDXMultiplier: boolean; override;
      (* THE DX MULTIPLIER -- see TContestBase.DXMultiplierKey (M11 S4). *)
      function DXMultiplierKey(const aQso: ContestExchange;
                               out aKey: DXMultiplierString): boolean; override;
   public
      (* DOES IT HAVE A ZONE MULTIPLIER? -- see
         TContestBase.HasZoneMultiplier (M11 S5 part 2). *)
      function HasZoneMultiplier: boolean; override;
      (* THE ZONE MULTIPLIER -- see TContestBase.ZoneMultiplierCount and
         ZoneMultiplierZones (M11 S5). *)
      function ZoneMultiplierCount: integer; override;
      function ZoneMultiplierZones: TZoneMultiplierZones; override;
   public
      (* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns. *)
      function LogColumns: TLogColumnSet; override;
      (* EDIT QSO'S CONTEST SPECIFIC BOXES -- see TContestBase.ContestSpecificValues. *)
      function ContestSpecificValues: TContestSpecificValues; override;
   end;

implementation

uses
   uCabrilloExchange,
   uADIF,
   SysUtils,
   uCanonicalExchange;

(* THE EXCHANGE IS RST AND A CQ ZONE, zero-padded to two digits.

   '%-7.2d' is a width of 7 with a PRECISION of 2 -- zone 3 prints as "03",
   left-aligned in seven columns. The precision is the part that matters and the
   part that looks like a typo: CQ WW zones are conventionally two digits, and a
   log full of "3" where the sponsor expects "03" is a formatting difference a
   robot scorer sees.

   THE JIDX HALF OF THE LEGACY ARM IS GONE. RSTZoneExchange is shared, and
   inside it `if Contest in [JIDXSSB, JIDXCW]` took the zone from MyState. It
   was dead -- the contest matrix shows JIDX always runs RSTPrefectureExchange
   -- and was deleted at M4 (2026-10-01) rather than given a class to live in. *)
(* THE ZONE COMES FROM aMy, NOT FROM Station.MyZone, and that is not
   interchangeable. PostUnit.ZoneSentForThisContest decides which zone a contest
   actually sends -- the ITU zone for an ITUZones contest, the CQ zone
   otherwise -- and puts the answer in aMy.MyZone. Station.MyZone is the raw
   global, which is always the CQ zone. Reading the snapshot here would undo
   that fix for every ITU contest that later shares this shape.

   AnsiString() EXPLICITLY: StrToIntDef resolves to the AnsiString overload, so a
   bare call narrows implicitly. A zone is ASCII digits, so the conversion is
   safe; saying so is the point. *)
function TContestCQWWBase.GetCabrilloSentExchange(const aMy: TMyStationExchange;
                                                  const aQso: ContestExchange;
                                                  const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloSentRSTZone(aMy, aQso, aCtx);
end;

function TContestCQWWBase.GetCabrilloReceivedExchange(const aMy: TMyStationExchange;
                                                      const aQso: ContestExchange;
                                                      const aCtx: TCabrilloQSOContext): string;
begin
   Result := CabrilloReceivedRSTZone(aMy, aQso, aCtx);
end;

function TContestCQWWBase.GetADIFSentExchange(const aMy: TMyStationExchange;
                                              const aQso: ContestExchange): string;
begin
   Result := Format('%-3d %-7.2d', [aQso.RSTSent, StrToIntDef(AnsiString(aMy.MyZone), 0)]);
end;

procedure TContestCQWWBase.DescribeSentExchange(aSent: TSentExchange);
begin
   aSent.RST;
   aSent.TwoDigitZone;
end;

procedure TContestCQWWBase.CalculateQSOPoints(var aQso: ContestExchange);
begin
   if aQso.QTH.Continent <> Station.MyContinent then
      begin
      aQso.QSOPoints := 3;
      end
   else if aQso.QTH.CountryID <> Station.MyCountry then
      begin
      if Station.MyContinent <> NorthAmerica then
         begin
         aQso.QSOPoints := 1;
         end
      else
         begin
         aQso.QSOPoints := 2;
         end;
      end
   else
      begin
      aQso.QSOPoints := 0;
      end;
end;

function TContestCQWWBase.UsesBand(aBand: BandType): boolean;
begin
   Result := aBand in [Band160, Band80, Band40, Band20, Band15, Band10];
end;

function TContestCQWWBase.GetFlags: TContestFlags;
begin
   Result := [cfQSOByBand, cfMultByBand, cfCQZoneMode];
end;

(* 60 MINUTES -- DXLog.net's CQWW.txt states MIN_OFF_TIME=60, which NY4I
   took as confirmation (Q60, 2026-10-15). *)
function TContestCQWWBase.GetMinimumOffTimeMinutes: integer;
begin
   Result := 60;
end;

(* THE 3830 FORM'S SUMMARY TABLE IS "Band QSOs Zones Countries", per band
   160-10 m then Total -- read from claimed-score posts on 3830scores.com for
   both runnings (2026-10-25: the CW and SSB editions' showrumor pages), and
   NY4I's statement of the form after CQ WW SSB 2026. Both runnings share it,
   so it is stated once, here. The rows are UsesBand's six bands. *)
function TContestCQWWBase.Get3830Summary: T3830SummaryLayout;
begin
   SetLength(Result.MultiplierColumns, 2);
   Result.MultiplierColumns[0] := Make3830Column('Zones', [rmZone]);
   Result.MultiplierColumns[1] := Make3830Column('Countries', [rmDX]);
end;

(* THE RST COMES OFF FIRST. SRX_STRING is '59 8' -- the received RST and the
   zone -- because the exporter prepends the RST to make the field symmetric
   with STX_STRING. The old code stored the whole thing as the QTH and then
   asked StrToIntDef for a zone, which answered 0 because '59 8' is not a
   number.

   AND A ZONE IS NOT A LOCATION. D7 emits no QTH for these QSOs at all;
   filling QTHString put a <QTH>59 8 into every re-exported record. The zone
   has its own field and CQZ already populates it. *)
procedure TContestCQWWBase.ApplyADIFImport(const aTemps: TADIFRecordTemps;
                                           const aSession: TADIFImportSession;
                                           var aExch: ContestExchange);
begin
   aExch.Zone := StrToIntDef(ExchangeFromSRXString(aTemps.SRX_String,
                                                   aExch.RSTReceived), 0);
end;

(* THE CANONICAL RECEIVED EXCHANGE -- uExchangeBuilder's arm for this
   contest, moved here at M9a (2026-10-02): the RST and the zone. It named
   CQWWCW and CQWWSSB, the family, so it is the family's. See
   TContestBase.CanonicalReceivedExchange; the caller collapses the
   whitespace. *)
function TContestCQWWBase.CanonicalReceivedExchange(const aQso: ContestExchange): string;
begin
   Result := RSTReceivedText(aQso) + ' ' + IntToStr(aQso.Zone);
end;

(* A DX MULTIPLIER AT EVERY STATION -- M11 S4 part 2, 2026-10-14: the trait
   CQ WW CW and SSB each stated (`CQDXCC`) until the kind was deleted. Once,
   here, as the key is. *)
function TContestCQWWBase.HasDXMultiplier: boolean;
begin
   Result := True;
end;

(* THE DX MULTIPLIER KEY -- M11 S4, 2026-10-14, moved from LOGDUPE.GetDXQTH.
   Every country counts: the key is the CTY country -- GetDXQTH's `else`
   arm, for the session's CQDXCC.
   Stated once, on the family base: CQ WW CW and SSB both ran CQDXCC. *)
function TContestCQWWBase.DXMultiplierKey(const aQso: ContestExchange;
                                          out aKey: DXMultiplierString): boolean;
begin
   aKey := aQso.QTH.CountryID;
   Result := True;
end;

(* THE ZONE MULTIPLIER -- M11 S5, 2026-10-14: the CQ zones, at every
   station. What the trait's CQZones gave LOGDUPE's zone count and the
   zone-list readers (LOGEDIT, POSTUNIT) through the session kind until
   S5. CQ WW CW and SSB both run it, so it is stated once, on their
   family base. *)
function TContestCQWWBase.ZoneMultiplierCount: integer;
begin
   Result := CQ_ZONE_MULTIPLIERS;
end;

(* IT HAS A ZONE MULTIPLIER, AT EVERY STATION -- M11 S5 part 2,
   2026-10-14: the answer the session kind gave (`kind <> NoZoneMults`)
   before the kind was deleted. *)
function TContestCQWWBase.HasZoneMultiplier: boolean;
begin
   Result := True;
end;

function TContestCQWWBase.ZoneMultiplierZones: TZoneMultiplierZones;
begin
   Result := zmzCQZones;
end;

(* THE LOG GRID'S COLUMNS -- see TContestBase.LogColumns (NY4I,
   2026-12-15: stated, never a default): the zone and the country. Stated once for the
   family: both runnings show the same columns. The mode is each leaf's. *)
function TContestCQWWBase.LogColumns: TLogColumnSet;
begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN + [logColDXMult, logColZoneMult];
end;

(* EDIT QSO'S CONTEST SPECIFIC BOXES -- see
   TContestBase.ContestSpecificValues (issue 486). None: this contest names no such value. *)
function TContestCQWWBase.ContestSpecificValues: TContestSpecificValues;
begin
   Result := [];
end;

end.
