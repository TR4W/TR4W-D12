unit uPortHolder;
{$I tr4w.inc}

(* WHO INSIDE TR4W HOLDS A SERIAL PORT OPEN -- issue #434.

  A failed open on Windows says 'error 5: Access is denied' and stops there.
  Very often the holder is TR4W itself: a keyer pointed at the radio's CAT
  port, a WinKeyer and a rotator on one adapter. This answers that question
  from the objects that already hold the ports. It adds no state and keeps no
  register of its own: each holder is asked, in this order --

    1. Radio 1 / Radio 2's CAT link  (TFactoryRadioBase.LentSerialLinkPort)
    2. the WinKeyer                  (uWinKey.WinKeyPort)
    3. a live rotator                (uRotatorControl.RotatorHoldingSerialPort)
    4. the CPU keyer's port table    (LogK1EA.KeyerPortTable)

  The CAT link is asked first so that a keyer borrowing the radio's port
  (issue #427) is named as the radio's.

  ONLY AN OPEN PORT IS A HOLDER. A failed keyer open leaves its own CLOSED
  object in KeyerPortTable under the very name being asked about; counting it
  would make every keyer failure blame "a keyer port" -- itself.

  WHAT IT CANNOT KNOW, and so never claims:
  - another PROGRAM holding the port (the OS does not say who);
  - a HamLib radio: THamLibDirect.UsesSerialLink is False and the port is
    opened inside the HamLib library, so no TSerialPort exists to ask;
  - a radio or rotator in the middle of a reconnect, whose port is closed at
    the instant of the question.

  MAIN THREAD ONLY. It reads objects the radio pollers, the WinKeyer reader
  and the rotator touch from their own threads; IsOpen is a read of a handle
  value, and the objects are freed only by main-thread teardown. *)

interface

(* The phrase for the TR4W component holding aPortName open, '' when none:
  'Radio 1''s CAT port (IC-7300)', 'the WinKeyer port', 'the rotator
  "Tower"', 'Radio 2''s CPU keyer port'. *)
function PortHolderDescription(const aPortName: string): string;

(* THE DECISION, pure, for the tests. aHeldNames[i] is a port held open by
  aHolders[i]; answers the first holder whose name is the same device as
  aPortName (uPortAddress.SameDeviceName), '' when none or when aPortName is
  ''. Both arrays must be the same length; the shorter one bounds the
  search. *)
function FirstPortHolder(const aPortName: string;
                         const aHeldNames, aHolders: array of string): string;

implementation

uses
   SysUtils,
   uPortAddress,       // SameDeviceName -- one rule for "the same port"
   uSerialPort,        // TSerialPort
   uFactoryRadioBase,  // TFactoryRadioBase.LentSerialLinkPort
   LogRadio,           // Radio1, Radio2
   LogK1EA,            // KeyerPortTable
   uWinKey,            // WinKeyPort
   uRotatorControl;    // RotatorHoldingSerialPort

function FirstPortHolder(const aPortName: string;
                         const aHeldNames, aHolders: array of string): string;
var
   i: Integer;
   n: Integer;
begin
   Result := '';
   if aPortName = '' then
      begin
      Exit;
      end;
   n := Length(aHeldNames);
   if Length(aHolders) < n then
      begin
      n := Length(aHolders);
      end;
   for i := 0 to n - 1 do
      begin
      if (aHeldNames[i] <> '') and SameDeviceName(aHeldNames[i], aPortName) then
         begin
         Result := aHolders[i];
         Exit;
         end;
      end;
end;

(* An open port's name and its holder, appended; a nil or closed port is
  skipped -- see the header for why closed never counts. *)
procedure AddIfOpen(const aPort: TSerialPort; const aHolder: string;
                    var aNames, aHolders: array of string; var aCount: Integer);
begin
   if (aPort = nil) or (not aPort.IsOpen) or (aCount > High(aNames)) then
      begin
      Exit;
      end;
   aNames[aCount] := aPort.PortName;
   aHolders[aCount] := aHolder;
   Inc(aCount);
end;

function CATHolderPhrase(const aSlot: string; const aRadioName: string): string;
begin
   if aRadioName = '' then
      begin
      Result := aSlot + '''s CAT port';
      end
   else
      begin
      Result := aSlot + '''s CAT port (' + aRadioName + ')';
      end;
end;

function PortHolderDescription(const aPortName: string): string;
const
   MAX_CLAIMS = 8;
var
   names: array[0..MAX_CLAIMS - 1] of string;
   holders: array[0..MAX_CLAIMS - 1] of string;
   count: Integer;
   rotator: string;
   keyerPort: TSerialPort;
   onR1: Boolean;
   onR2: Boolean;
begin
   Result := '';
   if aPortName = '' then
      begin
      Exit;
      end;
   count := 0;

   (* 1. The radios' CAT links. *)
   if Radio1.tFactoryObject <> nil then
      begin
      AddIfOpen(Radio1.tFactoryObject.LentSerialLinkPort,
                CATHolderPhrase('Radio 1', Trim(string(Radio1.RadioName))),
                names, holders, count);
      end;
   if Radio2.tFactoryObject <> nil then
      begin
      AddIfOpen(Radio2.tFactoryObject.LentSerialLinkPort,
                CATHolderPhrase('Radio 2', Trim(string(Radio2.RadioName))),
                names, holders, count);
      end;

   (* 2. The WinKeyer. *)
   AddIfOpen(WinKeyPort, 'the WinKeyer port', names, holders, count);

   (* Unused slots are '' (a managed array starts empty) and never match. *)
   Result := FirstPortHolder(aPortName, names, holders);
   if Result <> '' then
      begin
      Exit;
      end;

   (* 3. A rotator -- asked by name, because its list is its own. *)
   rotator := RotatorHoldingSerialPort(aPortName);
   if rotator <> '' then
      begin
      Result := 'the rotator "' + rotator + '"';
      Exit;
      end;

   (* 4. The CPU keyer's table, by name. Which radio keys on it is read from
     the radios' own references, the same ones ReleaseKeyerPort clears. *)
   keyerPort := KeyerPortTable.Find(aPortName);
   if (keyerPort <> nil) and keyerPort.IsOpen then
      begin
      onR1 := Radio1.tKeyerSerialPort = keyerPort;
      onR2 := Radio2.tKeyerSerialPort = keyerPort;
      if onR1 and onR2 then
         begin
         Result := 'the CPU keyer port shared by Radio 1 and Radio 2';
         end
      else if onR1 then
         begin
         Result := 'Radio 1''s CPU keyer port';
         end
      else if onR2 then
         begin
         Result := 'Radio 2''s CPU keyer port';
         end
      else
         begin
         Result := 'a CPU keyer port';
         end;
      end;
end;

end.
