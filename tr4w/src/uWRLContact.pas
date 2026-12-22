unit uWRLContact;
{$I tr4w.inc}

interface

(* Adapt a contact already interpreted by the contest/export pipeline. This
   unit knows ADIF and WRL field names, never contest types or park rules. *)
function WRLContactFromADIF(const aADIF, aStationCall: string): string;

const
   WRL_NOTES_MAX = 2000;
   (* The API's maxItems for myActivities and for theirActivities. *)
   WRL_ACTIVITIES_MAX = 7;
   (* A key the payload carries for the client alone: how many activity
      references were left out for the limit. WRLClient reads and removes it
      before the request, and tells the operator. *)
   WRL_LEFT_OUT_KEY = 'activitiesLeftOut';

(* The spec's notes maxLength, counted in characters (code points) of the JSON
   string. Cuts on a code point, never between the halves of a surrogate pair. *)
function WRLNotesLimit(const aText: string): string;

implementation

uses
   SysUtils, Classes, fpjson, uADIF, uPOTAReference;

function WRLNotesLimit(const aText: string): string;
var
   i, count: integer;
begin
   Result := aText;
   count := 0;
   i := 1;
   while i <= Length(aText) do
      begin
      Inc(count);
      if count > WRL_NOTES_MAX then
         begin
         Result := Copy(aText, 1, i - 1);
         Exit;
         end;
      if (Ord(aText[i]) >= $D800) and (Ord(aText[i]) <= $DBFF) and
         (i < Length(aText)) then
         begin
         Inc(i);
         end;
      Inc(i);
      end;
end;

function WRLContactFromADIF(const aADIF, aStationCall: string): string;
var
   fields: TADIFFieldList;
   body, timestamp: TJSONObject;
   format: TFormatSettings;
   mode, station: string;
   leftOut: integer;

   function Value(const aName: string): string;
   begin
      Result := ADIFFieldValue(fields, aName);
   end;

   procedure TextField(const aADIFName, aJSONName: string; aRequired: boolean = False);
   var
      text: string;
   begin
      text := Value(aADIFName);
      if text <> '' then
         begin
         body.Add(UTF8Encode(aJSONName), UTF8Encode(text));
         end
      else if aRequired then
         begin
         raise EConvertError.Create(UTF8Encode('Contact is missing ' + aADIFName));
         end
      else
         begin
         body.Add(UTF8Encode(aJSONName), TJSONNull.Create);
         end;
   end;

   procedure NumberField(const aADIFName, aJSONName: string; aRequired: boolean = False);
   var
      number: Double;
      text: string;
   begin
      text := Value(aADIFName);
      if (text <> '') and TryStrToFloat(UTF8Encode(text), number, format) then
         begin
         body.Add(UTF8Encode(aJSONName), number);
         end
      else if aRequired then
         begin
         raise EConvertError.Create(UTF8Encode('Contact is missing a numeric ' + aADIFName));
         end
      else
         begin
         body.Add(UTF8Encode(aJSONName), TJSONNull.Create);
         end;
   end;

   (* WRL's API has no contest-exchange fields, so the exchange rides in the one
      free-text field. COMMENT alone when there is no contest data (as before),
      else "<comment> | <CONTEST_ID>: sent <STX>, rcvd <SRX>". An edit that
      changes the exchange is a normal PATCH of notes; the value is never empty
      unless the comment and the contest data both are. *)
   procedure NotesField;
   var
      notes, contest, sent, rcvd, part: string;
   begin
      notes := Value('COMMENT');
      contest := Value('CONTEST_ID');
      sent := Value('STX_STRING');
      rcvd := Value('SRX_STRING');
      part := '';
      if (contest <> '') or (sent <> '') or (rcvd <> '') then
         begin
         if contest <> '' then
            begin
            part := contest;
            end;
         if sent <> '' then
            begin
            if part <> '' then
               begin
               part := part + ': ';
               end;
            part := part + 'sent ' + sent;
            end;
         if rcvd <> '' then
            begin
            if sent <> '' then
               begin
               part := part + ', ';
               end
            else if part <> '' then
               begin
               part := part + ': ';
               end;
            part := part + 'rcvd ' + rcvd;
            end;
         if notes <> '' then
            begin
            notes := notes + ' | ' + part;
            end
         else
            begin
            notes := part;
            end;
         end;
      notes := WRLNotesLimit(notes);
      if notes = '' then
         begin
         body.Add('notes', TJSONNull.Create);
         end
      else
         begin
         body.Add('notes', UTF8Encode(notes));
         end;
   end;

   (* THE WORKED STATION'S STATE: the ADIF STATE when the record has one,
      else the one state every located POTA_REF park names ('US-4562@US-CA'
      is CA), else null. Only the WRL upload reads the location; the ADIF
      itself is the contest's. *)
   procedure StateField;
   var
      state: string;
   begin
      state := Value('STATE');
      if state = '' then
         begin
         state := SharedStateOfPOTAReferences(Value('POTA_REF'));
         end;
      if state = '' then
         begin
         body.Add('state', TJSONNull.Create);
         end
      else
         begin
         body.Add('state', UTF8Encode(state));
         end;
   end;

   procedure Activities(const aPrefix, aJSONName: string);
   var
      activities: TJSONArray;

      procedure AddReferences(const aTag, aType: string);
      var
         refs: TStringList;
         activity: TJSONObject;
         i: integer;
         reference: string;
      begin
         refs := TStringList.Create;
         try
            refs.StrictDelimiter := True;
            refs.Delimiter := ',';
            refs.DelimitedText := UTF8Encode(Value(aPrefix + aTag));
            for i := 0 to refs.Count - 1 do
               begin
               reference := Trim(UTF8Decode(refs[i]));
               (* WRL TAKES THE REFERENCE AS THE PROGRAMME PUBLISHES IT; ADIF's
                  '@US-CA' location is not part of it, and an unknown reference
                  refuses the whole contact. The state travels as `state`. *)
               if aType = 'POTA' then
                  begin
                  reference := POTAParkOfReference(reference);
                  end;
               if (reference <> '') and
                  (activities.Count >= WRL_ACTIVITIES_MAX) then
                  begin
                  (* NY4I, 2026-12-22: send the first 7 and say so. *)
                  Inc(leftOut);
                  end
               else if reference <> '' then
                  begin
                  activity := TJSONObject.Create;
                  activities.Add(activity);
                  activity.Add('type', UTF8Encode(aType));
                  activity.Add('ref', UTF8Encode(reference));
                  end;
               end;
         finally
            refs.Free;
         end;
      end;

   begin
      activities := TJSONArray.Create;
      body.Add(UTF8Encode(aJSONName), activities);
      AddReferences('POTA_REF', 'POTA');
      AddReferences('SOTA_REF', 'SOTA');
      AddReferences('WWFF_REF', 'WWFF');
      AddReferences('IOTA', 'IOTA');
   end;

begin
   if not ParseADIFFieldsList(aADIF, fields) then
      begin
      raise EConvertError.Create('Expected one complete ADIF contact');
      end;
   leftOut := 0;
   format := DefaultFormatSettings;
   format.DecimalSeparator := '.';
   body := TJSONObject.Create;
   try
      TextField('CALL', 'call', True);
      TextField('BAND', 'band', True);
      NumberField('FREQ', 'freq', True);
      timestamp := TJSONObject.Create;
      body.Add('timestamp', timestamp);
      if (Value('QSO_DATE') = '') or (Value('TIME_ON') = '') then
         begin
         raise EConvertError.Create('Contact is missing its UTC date/time');
         end;
      timestamp.Add('qsoDate', UTF8Encode(Value('QSO_DATE')));
      timestamp.Add('timeOn', UTF8Encode(Value('TIME_ON')));
      mode := Value('SUBMODE');
      if mode = '' then
         begin
         mode := Value('MODE');
         end;
      if mode = '' then
         begin
         raise EConvertError.Create('Contact is missing its mode');
         end;
      body.Add('mode', UTF8Encode(mode));
      station := Value('STATION_CALLSIGN');
      if station = '' then
         begin
         station := aStationCall;
         end;
      if station = '' then
         begin
         raise EConvertError.Create('Contact is missing its station callsign');
         end;
      body.Add('stationCallsign', UTF8Encode(station));
      if Value('OPERATOR') = '' then
         begin
         body.Add('operator', UTF8Encode(station));
         end
      else
         begin
         TextField('OPERATOR', 'operator');
         end;
      TextField('RST_SENT', 'rstSent');
      TextField('RST_RCVD', 'rstRcvd');
      TextField('TX_PWR', 'txPwr');
      TextField('NAME', 'name');
      TextField('GRIDSQUARE', 'gridsquare');
      TextField('MY_GRIDSQUARE', 'myGridsquare');
      TextField('QTH', 'qth');
      StateField;
      NotesField;
      Activities('MY_', 'myActivities');
      Activities('', 'theirActivities');
      if leftOut > 0 then
         begin
         body.Add(WRL_LEFT_OUT_KEY, leftOut);
         end;
      Result := UTF8Decode(body.AsJSON);
   finally
      body.Free;
   end;
end;

end.
