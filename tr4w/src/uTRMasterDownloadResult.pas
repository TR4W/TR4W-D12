unit uTRMasterDownloadResult;
{$I tr4w.inc}
(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 *)

(* WHAT A TRMASTER.DTA DOWNLOAD HANDS BACK. A leaf, because the main window's
  handler names these in its interface: uTRMasterUpdate reaches LOGSCP and so
  MainUnit, and named there it changes the order in which units initialize
  (an access violation before the program starts, 2026-12-29). *)

interface

type
   (* tmdOlder: a good file arrived, and it is older than the one in use.
     NOTHING WAS REPLACED: the caller asks the operator, then calls
     InstallWaitingTRMaster or DiscardWaitingTRMaster. *)
   TTRMasterDownloadOutcome = (tmdFailed, tmdInstalled, tmdOlder);

   (* WHAT THE DOWNLOAD FOUND. The dates are 'yyyymmdd', '' for a file that has
     none; WaitingFile is set for tmdOlder alone. *)
   TTRMasterDownloadResult = class
   public
      Outcome: TTRMasterDownloadOutcome;
      WaitingFile: string;
      NewDate: string;
      InUseDate: string;
   end;

   (* Raised ON THE MAIN THREAD when the download finishes. aResult is valid
     only during the call. *)
   TTRMasterDownloadDoneEvent = procedure(Sender: TObject;
                                          aResult: TTRMasterDownloadResult) of object;

implementation

end.
