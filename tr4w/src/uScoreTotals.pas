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

(* THE APPLICATION'S HALF OF THE FINAL SCORE -- M6, 2026-10-02
  (docs/CONTEST_OWNERSHIP_DESIGN.md 5 and 7.7, stage 3).

  The contest owns the formula and the bonuses (TContestBase.FinalScore); the
  application owns the log and the sheet. This unit is where the two meet:

    GatherScoreTotals    reads the sheet and the counters into a TScoreTotals
    ResetLoggedQSOs,     keep the read-only view of the logged QSOs a bonus
    AddLoggedQSO         rule reads, alongside the totals
    ContestFinalScore    asks the session's contest for its final score
    ReportedMultTotals   the multiplier counts the program shows and posts

  LogEdit.TotalScore is the one caller of ContestFinalScore, and every reader
  of the score reads TotalScore. NOTHING HERE NAMES A CONTEST: what differs
  per contest is the contest's own class, asked through ActiveContest, or its
  identity when it has none.

  ---------------------------------------------------------------------------
  THE VIEW IS KEPT WITH THE TOTALS, NOT READ FROM THE DATABASE PER SCORE, AND
  THAT WAS MEASURED, NOT ASSUMED
  ---------------------------------------------------------------------------
  The first version read the SQLite log when a bonus rule first asked. Timed
  on a 5,000-QSO log (2026-10-02, a throwaway test against TLogRepository):
  659 ms in one statement, 676 ms in runs of 256 -- the cost is decoding a
  row (about 130 us each), not the query. TotalScore runs after every logged
  QSO, so a 1,500-QSO Missouri log would have paused about 200 ms on every
  Enter.

  So the view is a MIRROR, filled exactly where the totals are: emptied with
  them (LOGDUPE's DisposeOfMemoryAndZeroTotals), filled by the log's loader
  for every record it adds to the sheet (MainUnit.LoadinLog), and extended by
  live entry where it counts a new QSO (LOGSUBS2.LogContact). Every path
  found that changes a logged QSO -- the editor, the rescore, an import, a
  deletion, a network update -- already ends in LoadinLog, because the totals
  would be wrong otherwise. So the view and the totals are rebuilt together
  and can never describe two different logs, and a score costs a walk of
  memory. It holds what
  QSOCountsTowardTotals accepts, which is the loader's own test.

  MAIN THREAD ONLY. The loader and live entry run there; TotalScore answers a
  worker thread from its last main-thread score and never reaches here. *)
unit uScoreTotals;

{$I tr4w.inc}

interface

uses
   VC, uContestBase,
   uQsoMyFacts;   (* TQsoMyFacts -- a QSO's own station, kept in the view *)

(* THE TOTALS AS THE PROGRAM HOLDS THEM NOW -- see TScoreTotals. aContest is
   the session's contest: whether it has a prefix or a DX multiplier is its
   answer (M11 S3, S4), not the session's. *)
procedure GatherScoreTotals(aContest: TContestHandle; out aTotals: TScoreTotals);

(* THE VIEW, KEPT WITH THE TOTALS -- see the header. Reset empties it; Add
   keeps aQso when QSOCountsTowardTotals accepts it. *)
procedure ResetLoggedQSOs;
procedure AddLoggedQSO(const aQso: ContestExchange); overload;
(* AND THE QSO'S OWN STATION -- what TLoggedQSOView.MyFacts answers for it,
  so a whole-log rule reads where the QSO was worked (log schema 3). *)
procedure AddLoggedQSO(const aQso: ContestExchange;
                       const aMyFacts: TQsoMyFacts); overload;

(* The view itself, as a contest receives it: read-only. *)
function LoggedQSOView: TLoggedQSOView;

(* THE FINAL SCORE of aContest's log, from aTotals: its class, else its
   identity (a plain TContestBase -- the general formula, no bonus), over the
   view above. Main thread only. *)
function ContestFinalScore(aContest: TContestHandle;
                           const aTotals: TScoreTotals): longint;

(* THE MULTIPLIER COUNTS TO SHOW OR POST: the sheet's, with the ones only the
   whole log can count added (TContestBase.AddWholeLogMultipliers), so they are
   the multipliers the score was made with. The totals window, the summary
   sheet, the 3830 report and score posting read THIS; mo.MTotals alone lacks
   Vermont's grids and a mobile's activated counties (issues 133, 268).

   ANY THREAD. Off the main thread, which may not read the log, the added count
   is the one made with the last score, as LogEdit.TotalScore answers there. *)
function ReportedMultTotals(aContest: TContestHandle): TScoreMultTotals;

(* THE SCORE THE CABRILLO FILE CLAIMS, and THE PARTS OF THE SCORE -- issue 86.
   The same contest object and view as ContestFinalScore; see
   TContestBase.ClaimedScore and DescribeScoreParts. Main thread only. *)
function ContestClaimedScore(aContest: TContestHandle;
                             const aTotals: TScoreTotals): longint;
procedure DescribeContestScoreParts(aContest: TContestHandle;
                                    const aTotals: TScoreTotals;
                                    aParts: TScoreParts);

(* DOES A SPOT FOR aCall ON aBand AND aMode STILL HAVE A BONUS TO GIVE, in the
   open log? The session's contest answers over the view above
   (TContestBase.BonusStationStillGives); a contest with no bonus station, or
   no class, answers False without walking the log. Main thread only. *)
function BonusStationStillGivesInLog(aContest: TContestHandle;
                                     const aCall: string; aBand: BandType;
                                     aMode: ModeType): boolean;

implementation

uses
   SysUtils,
   uSettingsModel,
   LogWind,
   LogDupe,
   LogDom,
   uMults,
   uContestFactory,
   uContestRegistry,
   uCrashLog,   (* OnMainThread *)
   (* LogStoreRepository -- the open log's start_time (Q35). *)
   uLogStore,
   (* DoingAnyMults -- "counts multipliers", one statement shared with the
      WSJT-X decode gate (M11 S4 part 2). *)
   LogEdit;

var
   (* Created on first use, freed at finalization. The contest only ever sees
      it as a TLoggedQSOView, which has no way to write. *)
   GLoggedQSOs: TLoggedQSOList = nil;

   (* The whole log's multipliers when the main thread last counted them. *)
   GWholeLogMultipliers: integer = 0;

function LoggedQSOs: TLoggedQSOList;
begin
   if GLoggedQSOs = nil then
      begin
      GLoggedQSOs := TLoggedQSOList.Create;
      end;
   Result := GLoggedQSOs;
end;

function LoggedQSOView: TLoggedQSOView;
begin
   Result := LoggedQSOs;
end;

procedure ResetLoggedQSOs;
begin
   LoggedQSOs.Clear;
end;

procedure AddLoggedQSO(const aQso: ContestExchange);
begin
   AddLoggedQSO(aQso, NotCapturedMyFacts);
end;

procedure AddLoggedQSO(const aQso: ContestExchange;
                       const aMyFacts: TQsoMyFacts);
begin
   (* AS STORED (log schema 10): the view holds what the loader counts, and
      both read the contest's rule as it was stamped on the record. *)
   if StoredQSOCountsTowardTotals(aQso) then
      begin
      LoggedQSOs.Add(aQso, aMyFacts);
      end;
end;

(* The multiplier sheet's own counts, in the contest's type. *)
function SheetMultTotals: TScoreMultTotals;
var
   b: BandType;
   m: ModeType;
   r: RemainingMultiplierType;
begin
   for b := Low(BandType) to High(BandType) do
      begin
      for m := CW to Both do
         begin
         for r := Low(RemainingMultiplierType) to High(RemainingMultiplierType) do
            begin
            Result[b, m, r] := mo.MTotals[b, m, r];
            end;
         end;
      end;
end;

procedure GatherScoreTotals(aContest: TContestHandle; out aTotals: TScoreTotals);
var
   b: BandType;
   m: ModeType;
begin
   FillChar(aTotals, SizeOf(aTotals), 0);
   aTotals.Mults := SheetMultTotals;

   aTotals.QSOPoints := TotalQSOPoints;
   (* Its digital share -- issue 129; LOGDUPE sums both in one routine. *)
   aTotals.DigitalQSOPoints := TotalDigitalQSOPoints;
   if Settings.Qtc.Enable then
      begin
      aTotals.QTCPoints := TotalNumberQTCsProcessed;
      end;

   for b := Low(BandType) to High(BandType) do
      begin
      for m := CW to Both do
         begin
         aTotals.QSOs[b, m] := QSOTotals[b, m];
         end;
      end;

   aTotals.ScoredBand := SingleBand;
   aTotals.SessionCountsMultipliers := DoingAnyMults(aContest);

   (* THE LOG'S OWN START (Q35), read when the log was opened -- never the
      clock. No open log, or one with no start_time (every log until Q99),
      leaves 0, and LogContestYear falls back to the QSOs' dates. *)
   if LogStoreRepository <> nil then
      begin
      aTotals.LogStartTime := LogStoreRepository.LogStartTime;
      end;
end;

(* THE OBJECT THAT SCORES aContest -- THE ACTIVE OBJECT FIRST, because it
   carries the station (Winter Field Day's power, Idaho's county, the Salmon
   Run's mode category); a classless contest has none and its identity needs
   none. *)
function ScoringContest(aContest: TContestHandle): TContestBase;
begin
   Result := ActiveContest(aContest);
   if Result = nil then
      begin
      Result := ContestIdentity(aContest);
      end;
end;

procedure CountWholeLogMultipliers(aContest: TContestHandle;
                                   const aTotals: TScoreTotals);
begin
   GWholeLogMultipliers := ScoringContest(aContest).WholeLogMultiplierCount(
                              aTotals, LoggedQSOs);
end;

function ContestFinalScore(aContest: TContestHandle;
                           const aTotals: TScoreTotals): longint;
begin
   CountWholeLogMultipliers(aContest, aTotals);
   Result := ScoringContest(aContest).FinalScore(aTotals, LoggedQSOs,
                                                   GWholeLogMultipliers);
end;

function ReportedMultTotals(aContest: TContestHandle): TScoreMultTotals;
var
   totals: TScoreTotals;
begin
   if OnMainThread then
      begin
      GatherScoreTotals(aContest, totals);
      CountWholeLogMultipliers(aContest, totals);
      end;
   (* The identity: which cells the count goes to is no station's question, and
      ActiveContest's object is the main thread's. *)
   Result := SheetMultTotals;
   ContestIdentity(aContest).AddWholeLogMultipliers(Result, SingleBand,
                                                    GWholeLogMultipliers);
end;

function ContestClaimedScore(aContest: TContestHandle;
                             const aTotals: TScoreTotals): longint;
begin
   Result := ScoringContest(aContest).ClaimedScore(aTotals, LoggedQSOs);
end;

procedure DescribeContestScoreParts(aContest: TContestHandle;
                                    const aTotals: TScoreTotals;
                                    aParts: TScoreParts);
begin
   ScoringContest(aContest).DescribeScoreParts(aTotals, LoggedQSOs, aParts);
end;

function BonusStationStillGivesInLog(aContest: TContestHandle;
                                     const aCall: string; aBand: BandType;
                                     aMode: ModeType): boolean;
begin
   Result := ScoringContest(aContest).BonusStationStillGives(
                LoggedQSOs, aCall, aBand, aMode);
end;

finalization
   FreeAndNil(GLoggedQSOs);

end.
