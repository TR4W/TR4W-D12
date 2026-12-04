unit uDefinitionId;
{$I ..\tr4w.inc}

interface

type
   (* A definition whose id was shared with an earlier one and has been given
     its own while loading. *)
   TDefinitionRepair = record
      OldId, Name, NewId: string;
   end;
   TDefinitionRepairs = array of TDefinitionRepair;

function NewDefinitionId: string;

(* The id a repair gives.  THE SAME ANSWER EVERY LOAD, so that a file not yet
  re-saved does not look like a changed radio each time it is read. *)
function RepairedDefinitionId(const aOldId, aName: string): string;

implementation

uses SysUtils, md5;

function NewDefinitionId: string;
var
   guid: TGUID;
begin
   if CreateGUID(guid) <> 0 then
      begin
      (* A timestamp fallback can collide and attach the wrong credentials or
         queued work. Refuse creation rather than minting a non-unique ID. *)
      raise EInvalidOp.Create('A unique definition ID could not be generated');
      end;
   Result := Copy(string(GUIDToString(guid)), 2, 36);
end;

function RepairedDefinitionId(const aOldId, aName: string): string;
var
   hex: string;
begin
   hex := UpperCase(string(MD5Print(MD5String(UTF8Encode(aOldId + '|' + aName)))));
   Result := Copy(hex, 1, 8) + '-' + Copy(hex, 9, 4) + '-' + Copy(hex, 13, 4) +
             '-' + Copy(hex, 17, 4) + '-' + Copy(hex, 21, 12);
end;

end.
