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

(* THE ONE OFFER TO DOWNLOAD THE POTA PARK LIST -- issue 400 (NY4I, 2026-12-21:
  "add that question but only if an activator. We don't want to download things
  without the approving it").

  WHO ASKS: New Contest when the Activator box is ticked, the program's start
  when it opens a log that has MY PARK, and "Parks of this log" when it is opened
  (issue 524). A hunter is never asked, and neither is any other contest: the
  callers check first.

  ONCE PER INSTALLATION, whatever the answer, as MY GRID is offered. The list
  can be downloaded at any time from the park list itself or the Help menu. *)
unit uPOTAListOffer;

{$I tr4w.inc}

interface

var
   (* PUTS THE QUESTION AND ANSWERS TRUE FOR YES. The program assigns it; nil
     asks nothing, so a unit test or a headless run cannot meet a dialog. *)
   AskToDownloadParkList: function: boolean = nil;

(* Asks when there is no park list and it was never asked; starts the download
  on Yes. Nothing otherwise. Main thread. *)
procedure OfferParkListDownloadOnce;

implementation

uses
   SysUtils,
   uPOTAParks,          (* POTAListState, POTAParksFilePath, RequestPOTAParkDownload *)
   uRadioConfigApply;   (* OneTimeOfferShown, MarkOneTimeOfferShown *)

procedure OfferParkListDownloadOnce;
begin
   if (not Assigned(AskToDownloadParkList)) or
      (POTAListState <> plsNone)            or
      FileExists(POTAParksFilePath)         or
      OneTimeOfferShown(otoParkList) then
      begin
      Exit;
      end;

   (* BEFORE the question: a crash while it is up must not ask again. *)
   MarkOneTimeOfferShown(otoParkList);
   if AskToDownloadParkList() then
      begin
      RequestPOTAParkDownload;
      end;
end;

end.
