{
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
}
unit ComPortEnumerator;
{$I tr4w.inc}

{
  Enumerates the serial ports Windows currently reports, with their friendly
  names, so the port drop-down can show "COM14 - Silicon Labs CP210x" instead of
  a fixed list of SERIAL 1..20 that may or may not exist.

  Also supports the persistence question in docs\COMPort_Persistence.md: remember
  the operator's last choice and show it even when the device is unplugged,
  rather than silently dropping it.  See TRememberedPort / MatchRemembered.

  ---------------------------------------------------------------------------
  THREE THINGS TO KNOW BEFORE USING THIS
  ---------------------------------------------------------------------------

  1. TR4W CANNOT ADDRESS EVERY PORT WINDOWS REPORTS.  PortType is an enum whose
     ordinals 1..20 mean COM1..COM20 (MainUnit.ConvertPortTypeToCOMString; the
     same enum also encodes 21 = socket and 22..25 = LPT1..LPT4).  Windows
     routinely hands a USB adapter COM23, and TR4W has no way to represent that
     today.  Enumerating a port the operator then cannot select would be WORSE
     than the current fixed list, so every record carries Addressable, and
     callers must show unaddressable ports as disabled with a reason rather than
     silently omitting them -- "my radio is on COM23 and TR4W won't list it" is
     a support question either way; better to answer it in the dialog.

  2. THIS UNIT DOES NOT OPEN, CLOSE OR RECONNECT ANYTHING.  It answers "what
     does Windows see right now".  TR4W already owns reconnection in the factory
     reading thread (RECONNECT_INITIAL_DELAY and friends in uFactoryRadioBase),
     and a second mechanism reacting to device arrival would race it.

  3. THERE IS DELIBERATELY NO WM_DEVICECHANGE WINDOW HERE.  A message-only
     window has thread affinity (it must live on the thread that pumps the
     message loop) and its handler can re-enter during modal dialogs, which is
     exactly when the port list is on screen.  Refreshing when the dialog opens
     -- and when the operator asks -- gets the same result for a setup dialog
     that is open for seconds at a time.  If live hot-plug updates are ever
     wanted, add the notification window in the DIALOG unit, which already owns
     a window handle and a thread, and have it call Refresh.

  Note on the RTL: Delphi 12 ships NO Winapi.SetupApi unit for Win32 (the only
  SetupAPI declarations in the product are private to System.Win.Bluetooth), so
  the handful of imports needed are declared below.  They are `delayed` so a
  machine without setupapi.dll still loads TR4W.

  FPC 3.2.2 has no `delayed`, so under FPC the imports bind at load time and
  that guarantee is lost.  It is guarded rather than dropped because dropping it
  would silently give up the Delphi build's property too.  If the FPC build ever
  becomes the shipping one, the replacement is an explicit LoadLibrary +
  GetProcAddress table in this unit -- not removing the directive.
}

interface

uses
   {$IFDEF WINDOWS}
   Windows,
   uWin32Compat,   // RegisterDeviceNotificationW -- the FPC gap list
   {$ENDIF}
   SysUtils,
   Classes,
   uPortAddress,   // ComPortNumber, and SerialDeviceName which it inverts
   VC;   // for MAX_SERIAL_PORT -- see below

const
   (* ENUMERATION IS PER-PLATFORM, AND THE CALLER CAN ASK.

     Windows is SetupAPI plus the SERIALCOMM registry map; Linux is sysfs (see
     the Linux section in the implementation).  macOS has NEITHER and is still
     unimplemented -- it asks IOKit for IOSerialBSDClient, a third mechanism,
     and wants a Mac with an adapter on it to test against.  The portable half
     of this unit -- the records, the name parsing, the ordering, and matching
     a remembered port against a list -- is not gated, so the shape of the
     answer is the same everywhere; only the source of the list differs.

     On a platform with no implementation Refresh yields an EMPTY list, which is
     indistinguishable from "this machine has no serial ports".  That is exactly
     the silent downgrade this tree keeps being bitten by, so ASK THIS CONSTANT
     and tell the operator the list is unavailable instead of showing them
     nothing and letting them conclude their adapter is broken. *)
   ComPortEnumerationSupported =
      {$IF DEFINED(WINDOWS) OR DEFINED(LINUX) OR DEFINED(DARWIN)} True
      {$ELSE} False {$IFEND};

   // Highest COM number TR4W can address, taken from the PortType enum itself
   // rather than restated here.  A second copy of this number is precisely the
   // bug being fixed: the old ceiling of 20 lived in FIVE places (the enum, its
   // string array, ConvertPortTypeToCOMString, the dialog's combo loop and a
   // dozen range tests) and they had to be edited in lockstep.
   MAX_ADDRESSABLE_COM_PORT = MAX_SERIAL_PORT;

type
   TComPortInfo = record
      // The name the OPERATING SYSTEM uses: 'COM14' on Windows, '/dev/ttyUSB0'
      // on Linux.  A COM number is a Windows idea and an operator on Linux has
      // never seen one, so the device node is what is shown and what is
      // matched (NY4I, 2026-09-10).
      PortName: string;
      PortNumber: Integer;    // 14, or 0 when the name is not a COM name
      FriendlyName: string;   // 'Silicon Labs CP210x USB to UART Bridge (COM14)'
      DeviceDesc: string;     // 'USB Serial Port' -- fallback when no friendly name
      InstanceID: string;     // stable-ish device identity, e.g. 'FTDIBUS\VID_0403...'
      (* Linux only: the adapter's own name (uPortAddress.SERIAL_BY_ID), '' for none. *)
      PermanentName: string;
      Addressable: Boolean;   // False when PortNumber is outside 1..MAX (see note 1)
      Present: Boolean;       // False = Windows still KNOWS this port (it is in the
                              // registry, and Device Manager shows it under "show
                              // hidden devices") but the hardware is unplugged.
                              // Its friendly name is still available, which is what
                              // lets the UI say WHICH radio used to be on that port
                              // instead of an anonymous "not connected".
      (* 'COM14 - Silicon Labs CP210x...': the port first, always. *)
      function Describe: string;
      (* WHAT THE SETTINGS KEEP: the permanent name where there is one, so that a replug
        does not lose the port. *)
      function SavedAs: string;
   end;

   TComPortInfoArray = TArray<TComPortInfo>;

   // What the caller persisted about the last-used port.  Persist as much as is
   // convenient: matching degrades gracefully when fields are empty.
   TRememberedPort = record
      PortName: string;
      InstanceID: string;
      FriendlyName: string;
   end;

   // How a remembered port was resolved against what is present now.  The order
   // mirrors docs\COMPort_Persistence.md: identity first, name last.
   TPortMatchKind = (
      pmNone,         // nothing remembered
      pmInstanceID,   // same physical device, even if its COM number moved
      pmPortName,     // same COM number; may or may not be the same device
      pmOffline       // remembered, but not present right now
   );

   TComPortEnumerator = class(TObject)
   private
      FPorts: TComPortInfoArray;
      function IndexOfPortName(const APortName: string): Integer;
      function IndexOfInstanceID(const AInstanceID: string): Integer;
   public
      constructor Create;

      // Re-read what Windows reports.  Cheap enough to call whenever a dialog
      // opens; does no I/O on the ports themselves.
      procedure Refresh;

      function Count: Integer;
      function PortByName(const APortName: string; out AInfo: TComPortInfo): Boolean;
      function PortNames: TArray<string>;

      // Resolve a remembered selection against the current list.  When the
      // result is pmOffline, AInfo is filled in from ARemembered so the caller
      // can still display it (marked "not connected") instead of dropping it.
      function MatchRemembered(const ARemembered: TRememberedPort;
                               out AInfo: TComPortInfo): TPortMatchKind;

      property Ports: TComPortInfoArray read FPorts;
   end;

(* ComPortNumber MOVED to uPortAddress, 2026-09-10.  It is the INVERSE of
  SerialDeviceName and the two were being tested as a pair from different
  units; a rule and its inverse drifting apart is the whole reason that unit
  exists.  Re-exported here because this unit's callers ask it about the names
  it reports. *)

(* Orders a list the way the operator reads it: by COM number where there is
  one, and otherwise by name with any trailing number compared NUMERICALLY, so
  COM2 precedes COM10 and /dev/ttyUSB2 precedes /dev/ttyUSB10.  Exported
  because it is the one part of the platform bodies that is pure and therefore
  the one part a test can reach; both Refresh implementations call it. *)
procedure SortPorts(var aPorts: TComPortInfoArray);

(* TWO ADAPTERS THAT CANNOT BE TOLD APART -- same description, same serial number or none
  -- share one permanent name, and it may lead to either: neither keeps it. *)
procedure DropSharedPermanentNames(var aPorts: TComPortInfoArray);

(* What to save for a port saved as aName: the permanent name of the adapter that is
  there now, or aName itself. *)
function SavedNameFor(const aPorts: TComPortInfoArray; const aName: string): string;

// ---------------------------------------------------------------------------
// Serial-port arrival/removal notification.  WINDOWS ONLY -- it is a WM_
// message filter, so its very signature (HWND, WPARAM) is Win32.  The portable
// equivalent is not a translation of this: udev on Linux and IOKit notification
// on macOS both deliver on a file descriptor, not to a window.
//
// Wrapped here rather than in the dialog so the Win32 detail (the DBT_* codes
// and the DEV_BROADCAST_DEVICEINTERFACE filter, none of which Delphi 12 declares)
// stays with the rest of the COM-port knowledge.  A caller needs three lines:
// register on open, test the message, unregister on close.
//
// The window handle must belong to a thread that pumps messages -- which is why
// this is offered to the DIALOG and not used inside the enumerator itself.
// ---------------------------------------------------------------------------

{$IFDEF WINDOWS}
// Ask Windows to tell AWnd when a serial port appears or disappears.
// Returns nil on failure; notifications are simply not delivered in that case,
// which degrades to the previous refresh-on-drop-down behaviour.
function RegisterComPortNotification(AWnd: HWND): Pointer;

// Safe to call with nil; clears the handle.
procedure UnregisterComPortNotification(var AHandle: Pointer);

// True when a WM_DEVICECHANGE wParam means a device ARRIVED or was REMOVED.
// Other WM_DEVICECHANGE events (query-remove, config changes) are deliberately
// ignored -- acting on them would churn the list for no visible benefit.
function IsComPortArrivalOrRemoval(AWParam: WPARAM): Boolean;
{$ENDIF}

(* CAN TR4W'S SETTINGS NAME THIS PORT?  The ONE rule behind Addressable, used by
  every arm that sets it -- live Windows, live Linux, live macOS and the
  remembered-but-absent arm -- so they cannot disagree.

  WINDOWS: a COM number in 1..MAX_ADDRESSABLE_COM_PORT, exactly as before.  The
  Windows radio path still shadows a port with a PortType ordinal, and a COM
  number past the enum would be stored and then not opened.

  EVERYWHERE ELSE: any non-empty device name (issue 423, PORT_IDENTITY_PLAN
  step 5).  The store holds the OS name, every open path reads the name before
  the ordinal (uPortAddress.PortKindOf), and the CPU keyer's port table is
  keyed by name -- so /dev/ttyUSB0 is carried end to end without an ordinal. *)
function PortNameIsAddressable(const aPortName: string): Boolean;

implementation

// `delayed` raises W1002 (platform-specific symbol) on every import below.  That
// is exactly what we want here -- the point is to not require setupapi.dll at
// load time -- so silence the noise rather than leave six warnings in the build.
{$WARN SYMBOL_PLATFORM OFF}

{$IFDEF WINDOWS}

const
   SetupApiDll = 'setupapi.dll';

   // Ports class -- covers COM and LPT devices that are PRESENT.
   GUID_DEVCLASS_PORTS: TGUID = '{4D36E978-E325-11CE-BFC1-08002BE10318}';

   DIGCF_PRESENT = $00000002;

   SPDRP_DEVICEDESC   = $00000000;
   SPDRP_FRIENDLYNAME = $0000000C;

   DICS_FLAG_GLOBAL = $00000001;
   DIREG_DEV        = $00000001;

type
   // Named because Delphi will not accept an anonymous set as a var parameter.
   TPortNumberSet = set of Byte;

   HDEVINFO = Pointer;

   SP_DEVINFO_DATA = record
      cbSize: DWORD;
      ClassGuid: TGUID;
      DevInst: DWORD;
      Reserved: UINT_PTR;
   end;
   PSP_DEVINFO_DATA = ^SP_DEVINFO_DATA;

function SetupDiGetClassDevsW(ClassGuid: PGUID; Enumerator: PWideChar;
   hwndParent: HWND; Flags: DWORD): HDEVINFO; stdcall;
   external SetupApiDll name 'SetupDiGetClassDevsW';

function SetupDiEnumDeviceInfo(DeviceInfoSet: HDEVINFO; MemberIndex: DWORD;
   var DeviceInfoData: SP_DEVINFO_DATA): BOOL; stdcall;
   external SetupApiDll name 'SetupDiEnumDeviceInfo';

function SetupDiDestroyDeviceInfoList(DeviceInfoSet: HDEVINFO): BOOL; stdcall;
   external SetupApiDll name 'SetupDiDestroyDeviceInfoList';

function SetupDiGetDeviceRegistryPropertyW(DeviceInfoSet: HDEVINFO;
   const DeviceInfoData: SP_DEVINFO_DATA; Property_: DWORD;
   PropertyRegDataType: PDWORD; PropertyBuffer: PByte; PropertyBufferSize: DWORD;
   RequiredSize: PDWORD): BOOL; stdcall;
   external SetupApiDll name 'SetupDiGetDeviceRegistryPropertyW';

function SetupDiGetDeviceInstanceIdW(DeviceInfoSet: HDEVINFO;
   const DeviceInfoData: SP_DEVINFO_DATA; DeviceInstanceId: PWideChar;
   DeviceInstanceIdSize: DWORD; RequiredSize: PDWORD): BOOL; stdcall;
   external SetupApiDll name 'SetupDiGetDeviceInstanceIdW';

function SetupDiOpenDevRegKey(DeviceInfoSet: HDEVINFO;
   const DeviceInfoData: SP_DEVINFO_DATA; Scope, HwProfile, KeyType: DWORD;
   samDesired: REGSAM): HKEY; stdcall;
   external SetupApiDll name 'SetupDiOpenDevRegKey';

// ---------------------------------------------------------------------------

// Not declared by Delphi 12: the device-notification constants and filter struct.
// RegisterDeviceNotification / HDEVNOTIFY themselves DO come from Windows.
const
   DBT_DEVICEARRIVAL          = $8000;
   DBT_DEVICEREMOVECOMPLETE   = $8004;
   DBT_DEVTYP_DEVICEINTERFACE = $00000005;

   // The serial-port device interface class.
   GUID_DEVINTERFACE_COMPORT: TGUID = '{86E0D1E0-8089-11D0-9CE4-08003E301F73}';

type
   DEV_BROADCAST_DEVICEINTERFACE_W = record
      dbcc_size: DWORD;
      dbcc_devicetype: DWORD;
      dbcc_reserved: DWORD;
      dbcc_classguid: TGUID;
      dbcc_name: array[0..0] of WideChar;
   end;

function RegisterComPortNotification(AWnd: HWND): Pointer;
var
   filter: DEV_BROADCAST_DEVICEINTERFACE_W;
begin
   Result := nil;
   if AWnd = 0 then
      begin
      Exit;
      end;
   FillChar(filter, SizeOf(filter), 0);
   filter.dbcc_size       := SizeOf(filter);
   filter.dbcc_devicetype := DBT_DEVTYP_DEVICEINTERFACE;
   filter.dbcc_classguid  := GUID_DEVINTERFACE_COMPORT;
   Result := Pointer(RegisterDeviceNotificationW(AWnd, @filter,
                                                DEVICE_NOTIFY_WINDOW_HANDLE));
end;

procedure UnregisterComPortNotification(var AHandle: Pointer);
begin
   if AHandle <> nil then
      begin
      UnregisterDeviceNotification(HDEVNOTIFY(AHandle));
      AHandle := nil;
      end;
end;

function IsComPortArrivalOrRemoval(AWParam: WPARAM): Boolean;
begin
   Result := (AWParam = DBT_DEVICEARRIVAL) or (AWParam = DBT_DEVICEREMOVECOMPLETE);
end;

{$ENDIF}

{ TComPortInfo }

function TComPortInfo.Describe: string;
var
   detail: string;
begin
   (* THE PORT FIRST (issue 521): it is the part the operator needs, and at the
     end of a long name it was the part a narrow list cut off. Windows puts it
     there -- 'Silicon Labs CP210x USB to UART Bridge (COM14)' -- so it is
     taken off the end and put in front, where a Linux description, which
     names the ADAPTER only ('FTDI FT232R USB UART'), has always had it.

     macOS has no description at all: Refresh takes it from the node name, so
     '/dev/cu.usbserial-51100' was followed by ' - usbserial-51100' and the
     port no longer fitted its box. A description the name already contains
     adds nothing. *)
   detail := FriendlyName;
   if detail = '' then
      begin
      detail := DeviceDesc;
      end;
   detail := Trim(UnicodeStringReplace(detail, '(' + PortName + ')', '', [rfIgnoreCase]));

   if (detail = '') or (Pos(UpperCase(detail), UpperCase(PortName)) > 0) then
      begin
      Result := PortName;
      end

   else
      begin
      Result := PortName + ' - ' + detail;
      end;
end;

(* Splits a trailing run of digits off a port name, so COM2 sorts before COM10
  and /dev/ttyUSB2 before /dev/ttyUSB10.  Plain string order gets both wrong.
  aNumber is -1 when there is no trailing number at all. *)
procedure SplitTrailingNumber(const aName: string;
                              out aStem: string; out aNumber: Int64);
const
   // Longer than this is not a port number, and is refused rather than
   // overflowed.  Ten digits already exceeds every tty index a kernel emits.
   MAX_PORT_DIGITS = 9;
var
   i: Integer;
   firstDigit: Integer;
begin
   i := Length(aName);
   while (i > 0) and (aName[i] >= '0') and (aName[i] <= '9') do
      begin
      Dec(i);
      end;
   aStem      := Copy(aName, 1, i);
   aNumber    := -1;
   firstDigit := i + 1;

   if (Length(aName) - i = 0) or (Length(aName) - i > MAX_PORT_DIGITS) then
      begin
      Exit;
      end;

   (* Accumulated here rather than through StrToInt64Def.  SysUtils is compiled
     with String = AnsiString and this unit is UnicodeString, so every RTL
     string call from here narrows its argument -- which the build counts, and
     rightly.  The digits are already located; there is nothing left to parse. *)
   aNumber := 0;
   for i := firstDigit to Length(aName) do
      begin
      aNumber := (aNumber * 10) + (Ord(aName[i]) - Ord('0'));
      end;
end;

// Ordering as the operator reads it, on either platform.
function PortInfoBefore(const aLeft, aRight: TComPortInfo): Boolean;
var
   leftStem, rightStem: string;
   leftNumber, rightNumber: Int64;
begin
   (* A COM number, where both entries have one, IS the answer: it is what the
     dialog shows and what Windows renumbers. *)
   if (aLeft.PortNumber > 0) and (aRight.PortNumber > 0) then
      begin
      Result := aLeft.PortNumber < aRight.PortNumber;
      Exit;
      end;

   SplitTrailingNumber(aLeft.PortName,  leftStem,  leftNumber);
   SplitTrailingNumber(aRight.PortName, rightStem, rightNumber);
   if not UnicodeSameText(leftStem, rightStem) then
      begin
      Result := UnicodeCompareText(leftStem, rightStem) < 0;
      Exit;
      end;
   Result := leftNumber < rightNumber;
end;

(* Insertion sort -- this list is a handful of entries, never worth anything
  cleverer.  ONE sorter for every platform: it was written inline in the
  Windows body, and a second copy in the Linux one would be a copy that
  drifts. *)
procedure SortPorts(var aPorts: TComPortInfoArray);
var
   i: Integer;
   j: Integer;
   swap: TComPortInfo;
begin
   for i := 1 to High(aPorts) do
      begin
      swap := aPorts[i];
      j := i - 1;
      while (j >= 0) and PortInfoBefore(swap, aPorts[j]) do
         begin
         aPorts[j + 1] := aPorts[j];
         Dec(j);
         end;
      aPorts[j + 1] := swap;
      end;
end;

{$IFDEF WINDOWS}

{ helpers -- all four read the Windows device tree }

// Reads one SPDRP_* string property.  Returns '' when the device has none,
// which is normal -- not every port reports a friendly name.
function DeviceRegistryString(ADeviceInfoSet: HDEVINFO;
   const ADeviceInfoData: SP_DEVINFO_DATA; APropertyCode: DWORD): string;
var
   required: DWORD;
   buffer: TBytes;
begin
   Result := '';
   required := 0;
   // First call sizes the buffer; it is EXPECTED to fail.
   SetupDiGetDeviceRegistryPropertyW(ADeviceInfoSet, ADeviceInfoData,
      APropertyCode, nil, nil, 0, @required);
   if required = 0 then
      begin
      Exit;
      end;
   SetLength(buffer, required);
   if SetupDiGetDeviceRegistryPropertyW(ADeviceInfoSet, ADeviceInfoData,
      APropertyCode, nil, PByte(buffer), required, nil) then
      begin
      Result := PWideChar(@buffer[0]);
      end;
end;

function DeviceInstanceID(ADeviceInfoSet: HDEVINFO;
   const ADeviceInfoData: SP_DEVINFO_DATA): string;
var
   buffer: array[0..1023] of WideChar;
   required: DWORD;
begin
   Result := '';
   required := 0;
   if SetupDiGetDeviceInstanceIdW(ADeviceInfoSet, ADeviceInfoData, @buffer[0],
      Length(buffer), @required) then
      begin
      Result := buffer;
      end;
end;

// The COM name lives in the device's own registry key, value 'PortName'.  This
// is the authoritative name; the friendly name merely tends to contain it in
// parentheses, which is not something to parse.
function DevicePortName(ADeviceInfoSet: HDEVINFO;
   const ADeviceInfoData: SP_DEVINFO_DATA): string;
var
   key: HKEY;
   valueType: DWORD;
   size: DWORD;
   buffer: array[0..255] of WideChar;
begin
   Result := '';
   key := SetupDiOpenDevRegKey(ADeviceInfoSet, ADeviceInfoData,
      DICS_FLAG_GLOBAL, 0, DIREG_DEV, KEY_READ);
   if key = INVALID_HANDLE_VALUE then
      begin
      Exit;
      end;
   try
      size := SizeOf(buffer);
      valueType := 0;
      FillChar(buffer, SizeOf(buffer), 0);
      if RegQueryValueExW(key, 'PortName', nil, @valueType, PByte(@buffer[0]),
         @size) = ERROR_SUCCESS then
         begin
         if (valueType = REG_SZ) or (valueType = REG_EXPAND_SZ) then
            begin
            Result := buffer;
            end;
         end;
   finally
      RegCloseKey(key);
   end;
end;

// Merge the ports listed in HKLM\HARDWARE\DEVICEMAP\SERIALCOMM into the array
// built from the SetupAPI passes, skipping any port number already found.
// Value name = device path (\Device\VSerial7_0), value data = port name (COM36).
procedure AddDeviceMapPorts(var AFound: TComPortInfoArray; var AUsed: Integer;
   var APresent: TPortNumberSet);
var
   key: HKEY;
   index: DWORD;
   nameLen: DWORD;
   dataLen: DWORD;
   valueType: DWORD;
   nameBuf: array[0..255] of WideChar;
   dataBuf: array[0..255] of WideChar;
   portNum: Integer;
   duplicate: Boolean;
   i: Integer;
   info: TComPortInfo;
begin
   if RegOpenKeyExW(HKEY_LOCAL_MACHINE,
                    'HARDWARE\DEVICEMAP\SERIALCOMM', 0, KEY_READ, key) <> ERROR_SUCCESS then
      begin
      Exit;   // key absent on a machine with no serial ports at all
      end;
   try
      index := 0;
      while True do
         begin
         nameLen := Length(nameBuf);
         dataLen := SizeOf(dataBuf);
         FillChar(nameBuf, SizeOf(nameBuf), 0);
         FillChar(dataBuf, SizeOf(dataBuf), 0);
         if RegEnumValueW(key, index, @nameBuf[0], nameLen, nil, @valueType,
                          PByte(@dataBuf[0]), @dataLen) <> ERROR_SUCCESS then
            begin
            Break;
            end;
         Inc(index);
         if valueType <> REG_SZ then
            begin
            Continue;
            end;

         portNum := ComPortNumber(dataBuf);
         if portNum <= 0 then
            begin
            Continue;
            end;

         duplicate := False;
         for i := 0 to AUsed - 1 do
            begin
            if AFound[i].PortNumber = portNum then
               begin
               duplicate := True;
               Break;
               end;
            end;
         if duplicate then
            begin
            Continue;
            end;

         info := Default(TComPortInfo);
         info.PortName    := dataBuf;
         info.PortNumber  := portNum;
         info.DeviceDesc  := nameBuf;    // '\Device\VSerial7_0' -- better than blank
         info.Addressable := portNum <= MAX_ADDRESSABLE_COM_PORT;
         info.Present     := True;       // this key lists ports that exist NOW
         if AUsed = Length(AFound) then
            begin
            SetLength(AFound, AUsed + 16);
            end;
         AFound[AUsed] := info;
         Inc(AUsed);
         if portNum <= High(Byte) then
            begin
            Include(APresent, Byte(portNum));
            end;
         end;
   finally
      RegCloseKey(key);
   end;
end;

{$ENDIF}

{ TComPortEnumerator }

constructor TComPortEnumerator.Create;
begin
   inherited Create;
   Refresh;
end;

{$IFDEF WINDOWS}

procedure TComPortEnumerator.Refresh;
var
   deviceInfoSet: HDEVINFO;
   deviceInfoData: SP_DEVINFO_DATA;
   index: DWORD;
   found: TComPortInfoArray;
   info: TComPortInfo;
   used: Integer;
   i: Integer;
   presentPorts: TPortNumberSet;   // port numbers reported by the DIGCF_PRESENT pass
begin
   SetLength(FPorts, 0);
   SetLength(found, 0);
   used := 0;
   presentPorts := [];

   // PASS 1 -- DIGCF_PRESENT: which ports are physically here right now.
   // Only the port NUMBERS are needed; pass 2 collects the detail.
   deviceInfoSet := SetupDiGetClassDevsW(@GUID_DEVCLASS_PORTS, nil, 0, DIGCF_PRESENT);
   if deviceInfoSet <> Pointer(INVALID_HANDLE_VALUE) then
      begin
      try
         index := 0;
         FillChar(deviceInfoData, SizeOf(deviceInfoData), 0);
         deviceInfoData.cbSize := SizeOf(SP_DEVINFO_DATA);
         while SetupDiEnumDeviceInfo(deviceInfoSet, index, deviceInfoData) do
            begin
            Inc(index);
            i := ComPortNumber(DevicePortName(deviceInfoSet, deviceInfoData));
            if (i > 0) and (i <= High(Byte)) then
               begin
               Include(presentPorts, Byte(i));
               end;
            FillChar(deviceInfoData, SizeOf(deviceInfoData), 0);
            deviceInfoData.cbSize := SizeOf(SP_DEVINFO_DATA);
            end;
      finally
         SetupDiDestroyDeviceInfoList(deviceInfoSet);
      end;
      end;

   // PASS 2 -- no DIGCF_PRESENT: every port Windows KNOWS, including devices that
   // are currently unplugged.  This is what Device Manager shows under "show
   // hidden devices", and it is why an absent port can still be named: the
   // friendly name lives in the registry and outlives the cable.  Without this
   // pass an unplugged adapter degrades to an anonymous "not connected" and the
   // operator cannot tell WHICH radio used to be there.
   deviceInfoSet := SetupDiGetClassDevsW(@GUID_DEVCLASS_PORTS, nil, 0, 0);
   if deviceInfoSet = Pointer(INVALID_HANDLE_VALUE) then
      begin
      Exit;
      end;
   try
      index := 0;
      FillChar(deviceInfoData, SizeOf(deviceInfoData), 0);
      deviceInfoData.cbSize := SizeOf(SP_DEVINFO_DATA);
      while SetupDiEnumDeviceInfo(deviceInfoSet, index, deviceInfoData) do
         begin
         Inc(index);
         info := Default(TComPortInfo);
         info.PortName := DevicePortName(deviceInfoSet, deviceInfoData);
         // The Ports class also contains LPT devices; keep only COM names.
         if ComPortNumber(info.PortName) > 0 then
            begin
            info.PortNumber   := ComPortNumber(info.PortName);
            info.FriendlyName := DeviceRegistryString(deviceInfoSet, deviceInfoData, SPDRP_FRIENDLYNAME);
            info.DeviceDesc   := DeviceRegistryString(deviceInfoSet, deviceInfoData, SPDRP_DEVICEDESC);
            info.InstanceID   := DeviceInstanceID(deviceInfoSet, deviceInfoData);
            info.Addressable  := PortNameIsAddressable(info.PortName);
            info.Present      := (info.PortNumber <= High(Byte)) and
                                 (Byte(info.PortNumber) in presentPorts);
            if used = Length(found) then
               begin
               SetLength(found, used + 16);
               end;
            found[used] := info;
            Inc(used);
            end;
         FillChar(deviceInfoData, SizeOf(deviceInfoData), 0);
         deviceInfoData.cbSize := SizeOf(SP_DEVINFO_DATA);
         end;
   finally
      SetupDiDestroyDeviceInfoList(deviceInfoSet);
   end;

   // PASS 3 -- HKLM\HARDWARE\DEVICEMAP\SERIALCOMM.  Not every serial port is a PnP
   // device: virtual-port software (VSPMGR, com0com, Eltima and friends) commonly
   // registers a port ONLY here, so it never appears in the Ports device class and
   // is invisible to the two SetupAPI passes above -- and to Device Manager.
   // Bench-found: VSPMGR's COM36/COM37 pair was absent from the class enumeration
   // while sitting plainly in this key.  Anything found here is by definition
   // present (the key lists live ports), and carries the device name (e.g.
   // \Device\VSerial7_0) as its description, since there is no friendly name.
   AddDeviceMapPorts(found, used, presentPorts);

   SetLength(found, used);
   SortPorts(found);
   FPorts := found;
end;

{$ELSE}
{$IFDEF LINUX}

(* ------------------------------------------------------------------ LINUX --

  LINUX HAS NO ENUMERATION API, SO THE LIST COMES FROM sysfs.  /sys/class/tty
  holds an entry for every tty the kernel knows, the large majority of which
  are virtual consoles and 8250 slots no cable will ever reach.  Two tests
  separate the real ones, and both were checked on the bench machine (Linux
  Mint, an FTDI FT232R on /dev/ttyUSB0, 2026-09-10):

    * a `device` symlink must be present -- a virtual console has none;
    * where a `type` attribute exists it must not be 0.  That is the 8250
      driver's PORT_UNKNOWN, which a PC reports for the 32 ttyS slots it
      registers whether or not the hardware is there.  On that machine every
      one of ttyS0..ttyS31 read 0, and ttyUSB0 has no `type` attribute at all,
      which is the USB and ACM case and is real.

  THE NAME IS THE DEVICE NODE -- /dev/ttyUSB0, not 'SERIAL 1' (NY4I).

  IDENTITY COMES FROM /dev/serial/by-id, the closest thing Linux has to a
  Windows device instance id: udev builds that name from the adapter's own USB
  descriptors, serial number included, so it survives a replug that moves
  ttyUSB0 to ttyUSB1.  That is exactly what MatchRemembered wants, and it is
  why the by-id directory is read rather than ignored as decoration.

  NOTHING HERE IS A RAW SYSCALL, which is the standing rule.  A directory is
  FindFirst/FindNext, a symlink is SysUtils.FileGetSymLinkTarget, and an
  attribute is a TFileStream.  The one place a real path would normally have to
  be resolved -- walking from the tty up to the USB device carrying the vendor
  strings -- does not need to be, because the kernel resolves the '..' segments
  itself: FileExists on 'device/../../product' reaches the right directory. *)

const
   SYS_CLASS_TTY    = '/sys/class/tty/';

   // How far above the tty to look for the USB descriptors.  The bench adapter
   // needs two ('device' is the tty itself, its parent the interface, and the
   // grandparent the device); the extra headroom costs four FileExists calls
   // and covers a hub or composite device putting them further up.
   USB_PARENT_LEVELS = 6;

(* One sysfs attribute.  These are single-line text files, and '' is returned
  for anything unreadable -- every caller treats that as "not stated".

  NOT TStringList.LoadFromFile, WHICH CANNOT READ sysfs.  A sysfs attribute
  stats as 4096 bytes and returns however many it actually has, and
  TStrings.LoadFromStream sizes its buffer from Stream.Size and then calls
  ReadBuffer, which raises EReadError on the short read.  Reading with
  TFileStream.Read and believing its return value is the whole difference. *)
function SysAttr(const aPath: string): string;
var
   stream: TFileStream;
   data: TBytes;
   got: LongInt;
   lineEnd: Integer;
begin
   Result := '';
   if not FileExists(aPath) then
      begin
      Exit;
      end;

   try
      stream := TFileStream.Create(aPath, fmOpenRead or fmShareDenyNone);
   except
      (* An attribute a driver publishes and then refuses to read is normal;
        so is one that needs privilege.  A port with no friendly name is still
        a port. *)
      Exit;
   end;
   try
      SetLength(data, 512);
      got := stream.Read(data[0], Length(data));
      if got <= 0 then
         begin
         Exit;
         end;
      SetLength(data, got);
      Result := TEncoding.UTF8.GetString(data);
   finally
      stream.Free;
   end;

   lineEnd := Pos(#10, Result);
   if lineEnd > 0 then
      begin
      Result := Copy(Result, 1, lineEnd - 1);
      end;
   Result := Trim(Result);
end;

// The last component of a symlink's target: 'ftdi_sio' from device/driver,
// 'ttyUSB0' from a /dev/serial/by-id entry.
function LinkTargetName(const aLink: string): string;
var
   target: RawByteString;
begin
   Result := '';
   if FileGetSymLinkTarget(RawByteString(aLink), target) then
      begin
      Result := ExtractFileName(ExcludeTrailingPathDelimiter(Trim(string(target))));
      end;
end;

// Is this /sys/class/tty entry a port a cable can reach?  See the block
// comment above for why these two tests and not others.
function IsRealSerialTTY(const aClassDir: string): Boolean;
var
   portKind: string;
begin
   Result := False;
   if not DirectoryExists(aClassDir + 'device') then
      begin
      Exit;
      end;

   portKind := SysAttr(aClassDir + 'type');
   if portKind = '0' then
      begin
      Exit;
      end;
   Result := True;
end;

(* The adapter's own description, from the USB device a few levels above the
  tty.  Returns '' for a port that is not on USB -- a motherboard UART has no
  descriptors and its caller falls back to the driver name. *)
function UsbDescription(const aClassDir: string; out aSerial: string): string;
var
   up: string;
   i: Integer;
begin
   Result  := '';
   aSerial := '';
   up := aClassDir + 'device/';
   for i := 1 to USB_PARENT_LEVELS do
      begin
      up := up + '../';
      if FileExists(up + 'product') then
         begin
         aSerial := SysAttr(up + 'serial');
         Result  := Trim(SysAttr(up + 'manufacturer') + ' ' + SysAttr(up + 'product'));
         Exit;
         end;
      end;
end;

(* node basename -> the /dev/serial/by-id name pointing at it.  The directory
  is absent on a machine with no USB serial adapter, which is not an error. *)
procedure LoadSerialByIdMap(const aMap: TStringList);
var
   rec: TSearchRec;
   entryName: string;
   node: string;
begin
   aMap.Clear;
   if FindFirst(SERIAL_BY_ID + '*', faAnyFile, rec) <> 0 then
      begin
      Exit;
      end;
   try
      repeat
         (* CONVERTED ONCE, EXPLICITLY.  TSearchRec.Name is a RawByteString on
           a target whose String is UnicodeString, which this one is, so every
           use of it would otherwise widen implicitly and silently.  A udev
           by-id name is ASCII, so there is nothing to lose -- but the
           conversion is written down rather than left to the compiler. *)
         entryName := string(rec.Name);
         if (entryName = '.') or (entryName = '..') then
            begin
            Continue;
            end;

         node := LinkTargetName(SERIAL_BY_ID + entryName);
         if node <> '' then
            begin
            aMap.Values[node] := entryName;
            end;
      until FindNext(rec) <> 0;
   finally
      FindClose(rec);
   end;
end;

procedure TComPortEnumerator.Refresh;
var
   rec: TSearchRec;
   byId: TStringList;
   found: TComPortInfoArray;
   used: Integer;
   info: TComPortInfo;
   entryName: string;
   classDir: string;
   node: string;
   usbSerial: string;
   driver: string;
begin
   SetLength(FPorts, 0);
   SetLength(found, 0);
   used := 0;

   byId := TStringList.Create;
   try
      LoadSerialByIdMap(byId);

      if FindFirst(SYS_CLASS_TTY + '*', faAnyFile, rec) <> 0 then
         begin
         Exit;
         end;
      try
         repeat
            // Converted once -- see the note in LoadSerialByIdMap.
            entryName := string(rec.Name);
            if (entryName = '.') or (entryName = '..') then
               begin
               Continue;
               end;

            classDir := SYS_CLASS_TTY + entryName + '/';
            if not IsRealSerialTTY(classDir) then
               begin
               Continue;
               end;

            (* The kernel can list a tty whose node was never created.
              Offering it would produce an open that cannot succeed. *)
            node := '/dev/' + entryName;
            if not FileExists(node) then
               begin
               Continue;
               end;

            info := Default(TComPortInfo);
            info.PortName     := node;
            info.PortNumber   := 0;   // there is no COM number -- see Addressable
            info.FriendlyName := UsbDescription(classDir, usbSerial);
            info.InstanceID   := byId.Values[entryName];
            if info.InstanceID = '' then
               begin
               info.InstanceID := usbSerial;
               end
            else
               begin
               info.PermanentName := SERIAL_BY_ID + info.InstanceID;
               end;

            driver := LinkTargetName(classDir + 'device/driver');
            info.DeviceDesc := driver;
            if info.FriendlyName = '' then
               begin
               info.FriendlyName := driver;
               end;

            (* ADDRESSABLE SINCE ISSUE 423.  Addressable asks whether TR4W's
              CONFIG VOCABULARY can name this port.  Until then it could not --
              a port travelled as 'SERIAL n' and no ordinal means /dev/ttyUSB0
              -- so it was listed with that reason.  The store now holds the
              device name and every open path reads it; see
              PortNameIsAddressable. *)
            info.Addressable := PortNameIsAddressable(info.PortName);
            info.Present     := True;

            if used = Length(found) then
               begin
               SetLength(found, used + 16);
               end;
            found[used] := info;
            Inc(used);
         until FindNext(rec) <> 0;
      finally
         FindClose(rec);
      end;
   finally
      byId.Free;
   end;

   SetLength(found, used);
   DropSharedPermanentNames(found);
   SortPorts(found);
   FPorts := found;
end;

{$ELSE}
{$IFDEF DARWIN}

(* MACOS: THE CALLOUT DEVICES IN /dev, AND ONLY THOSE.

  There is no /sys and no /dev/serial/by-id here, so there is nothing to walk
  for descriptors -- the kernel puts the adapter's identity IN THE NODE NAME:

      /dev/cu.usbserial-A50285BI      an FTDI, serial A50285BI
      /dev/cu.SLAB_USBtoUART          a Silicon Labs CP210x
      /dev/cu.Bluetooth-Incoming-Port a Bluetooth rfcomm channel

  cu, NOT tty, AND THE DIFFERENCE MATTERS. Every one of these has a /dev/tty.*
  twin, and opening the tty node BLOCKS until carrier is asserted -- the modem
  semantic macOS still honours. A radio on a USB adapter asserts no carrier, so
  the tty twin is an open that hangs. nkinar/GetComPortList, which NY4I offered
  as the reference for this arm, matches (tty|cu) because it only LISTS names;
  TR4W opens them, so it takes the callout node and leaves the twin out rather
  than offering a port that cannot work.

  VERIFIED ON mac-ci, 2026-09-16 -- COMPILED AND RUN, not just compiled.

  This block used to say the arm was unverified and wanted one compile before
  it was believed. It got better than that. A probe linking this unit ran on
  the Mac mini against a real FTDI adapter and printed:

      count = 3
      /dev/cu.Bluetooth-Incoming-Port   -> Bluetooth-Incoming-Port
      /dev/cu.debug-console             -> debug-console
      /dev/cu.usbserial-A9EQDV5R        -> usbserial-A9EQDV5R

  Every claim this comment makes held: FindFirst with faAnyFile DOES match a
  character device under /dev (a compile could never have shown that -- a
  broken scan returns zero ports and reads as "no serial ports"); the 'cu.'
  strip gives an identity that IS the adapter's own serial, stable across
  replug; Addressable came back False and Present True on all three; the
  insertion sort ordered them by node name through PortInfoBefore's
  SplitTrailingNumber fallback, since every PortNumber here is 0; and
  PortByName resolved a name the scan itself produced.

  WHAT IT STILL DOES NOT PROVE: that TR4W can TALK to that adapter. This unit
  answers "what does the OS see", nothing more -- see note 2 at the top. No
  radio has been driven over a Mac serial port from this program.

  RUNNING A PROBE THERE USED TO NEED A WORKAROUND and no longer does. Every
  link on that box died with "ld: library 'c' not found", which reads as a
  missing SDK and is not: its fpc.cfg sat in bin/aarch64-darwin while FPC
  searches bin/etc, so the config -- with the RTL paths, the -Fl library paths
  and the -XR sysroot in it -- was never read at all. A symlink at ~/.fpc.cfg,
  the first path FPC looks in, fixed it for every build on the machine.

  The reason that is worth knowing here rather than only in a runbook: the
  failure names the linker, so it invites an SDK hunt. Both SDKs were present
  the whole time. *)
procedure TComPortEnumerator.Refresh;
const
   DEV_DIR    = '/dev/';
   CALLOUT    = 'cu.';
var
   rec: TSearchRec;
   found: TComPortInfoArray;
   used: Integer;
   info: TComPortInfo;
   entryName: string;
   suffix: string;
begin
   SetLength(FPorts, 0);
   SetLength(found, 0);
   used := 0;

   if FindFirst(DEV_DIR + CALLOUT + '*', faAnyFile, rec) <> 0 then
      begin
      (* A Mac with no serial adapter has no cu.* at all beyond the Bluetooth
        node, and on some machines not even that. Not an error. *)
      Exit;
      end;
   try
      repeat
         // Converted once, explicitly -- see the note in LoadSerialByIdMap.
         entryName := string(rec.Name);
         if (entryName = '.') or (entryName = '..') then
            begin
            Continue;
            end;

         info := Default(TComPortInfo);
         info.PortName   := DEV_DIR + entryName;
         info.PortNumber := 0;   // no COM number -- see Addressable below

         (* THE SUFFIX IS THE IDENTITY AND THE DESCRIPTION, because macOS has
           no by-id directory and no sysfs to ask. 'cu.usbserial-A50285BI'
           gives 'usbserial-A50285BI', which is stable across replug for any
           adapter whose serial is in its descriptors. *)
         suffix := Copy(entryName, Length(CALLOUT) + 1, MaxInt);
         info.FriendlyName := suffix;
         info.DeviceDesc   := suffix;
         info.InstanceID   := suffix;

         (* ADDRESSABLE SINCE ISSUE 423, for the same reason as Linux -- see
           PortNameIsAddressable. *)
         info.Addressable := PortNameIsAddressable(info.PortName);
         info.Present     := True;

         if used = Length(found) then
            begin
            SetLength(found, used + 16);
            end;
         found[used] := info;
         Inc(used);
      until FindNext(rec) <> 0;
   finally
      FindClose(rec);
   end;

   SetLength(found, used);
   SortPorts(found);
   FPorts := found;
end;

{$ELSE}

(* No enumeration on this platform.  See ComPortEnumerationSupported above: a
  caller that shows this list without testing that constant shows an empty one,
  which reads as "no serial ports" rather than "not implemented".  Refresh is
  still a legal call and still leaves the object in a consistent state. *)
procedure TComPortEnumerator.Refresh;
begin
   SetLength(FPorts, 0);
end;

{$ENDIF}
{$ENDIF}
{$ENDIF}

function PortNameIsAddressable(const aPortName: string): Boolean;
{$IFDEF WINDOWS}
var
   n: Integer;
{$ENDIF}
begin
   {$IFDEF WINDOWS}
   n := ComPortNumber(aPortName);
   Result := (n > 0) and (n <= MAX_ADDRESSABLE_COM_PORT);
   {$ELSE}
   Result := Trim(aPortName) <> '';
   {$ENDIF}
end;

function TComPortEnumerator.Count: Integer;
begin
   Result := Length(FPorts);
end;

function TComPortEnumerator.IndexOfPortName(const APortName: string): Integer;
var
   i: Integer;
begin
   Result := -1;
   if APortName = '' then
      begin
      Exit;
      end;
   for i := 0 to High(FPorts) do
      begin
      if SameText(FPorts[i].PortName, APortName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TComPortEnumerator.IndexOfInstanceID(const AInstanceID: string): Integer;
var
   i: Integer;
begin
   Result := -1;
   if AInstanceID = '' then
      begin
      Exit;
      end;
   for i := 0 to High(FPorts) do
      begin
      if SameText(FPorts[i].InstanceID, AInstanceID) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TComPortEnumerator.PortByName(const APortName: string;
   out AInfo: TComPortInfo): Boolean;
var
   index: Integer;
begin
   index := IndexOfPortName(APortName);
   Result := index >= 0;
   if Result then
      begin
      AInfo := FPorts[index];
      end
   else
      begin
      AInfo := Default(TComPortInfo);
      end;
end;

function TComPortInfo.SavedAs: string;
begin
   Result := PermanentName;
   if Result = '' then
      begin
      Result := PortName;
      end;
end;

procedure DropSharedPermanentNames(var aPorts: TComPortInfoArray);
var
   i, j: Integer;
   link: string;
begin
   for i := 0 to High(aPorts) do
      begin
      link := aPorts[i].PermanentName;
      if link = '' then
         begin
         Continue;
         end;
      for j := 0 to High(aPorts) do
         begin
         (* Its twin has no name of its own: InstanceID is the serial number, or ''. *)
         if (j <> i) and (aPorts[j].PermanentName = '') and
            (aPorts[j].FriendlyName = aPorts[i].FriendlyName) and
            ((aPorts[j].InstanceID = '') or (Pos(aPorts[j].InstanceID, link) > 0)) then
            begin
            aPorts[i].PermanentName := '';
            end;
         end;
      end;
end;

function SavedNameFor(const aPorts: TComPortInfoArray; const aName: string): string;
var
   i: Integer;
begin
   Result := aName;
   for i := 0 to High(aPorts) do
      begin
      if aPorts[i].PortName = Trim(aName) then
         begin
         Result := aPorts[i].SavedAs;
         end;
      end;
end;

function TComPortEnumerator.PortNames: TArray<string>;
var
   i: Integer;
begin
   SetLength(Result, Length(FPorts));
   for i := 0 to High(FPorts) do
      begin
      Result[i] := FPorts[i].PortName;
      end;
end;

function TComPortEnumerator.MatchRemembered(const ARemembered: TRememberedPort;
   out AInfo: TComPortInfo): TPortMatchKind;
var
   index: Integer;
begin
   AInfo := Default(TComPortInfo);

   if (ARemembered.PortName = '') and (ARemembered.InstanceID = '') then
      begin
      Result := pmNone;
      Exit;
      end;

   // 1. Same physical device, wherever Windows put it this time.
   index := IndexOfInstanceID(ARemembered.InstanceID);
   if index >= 0 then
      begin
      AInfo := FPorts[index];
      Result := pmInstanceID;
      Exit;
      end;

   // 2. Same COM number.  Deliberately weaker than identity: COM5 is a current
   //    assignment, not a device, so this can land on a DIFFERENT adapter that
   //    inherited the number.  Callers that care should show what they matched.
   index := IndexOfPortName(ARemembered.PortName);
   if index >= 0 then
      begin
      AInfo := FPorts[index];
      Result := pmPortName;
      Exit;
      end;

   // 3. Remembered but absent.  Hand back what was persisted so the caller can
   //    show "Last used: COM5 (not connected)" rather than silently forgetting
   //    the operator's choice -- see docs\COMPort_Persistence.md.
   AInfo.PortName     := ARemembered.PortName;
   AInfo.PortNumber   := ComPortNumber(ARemembered.PortName);
   AInfo.FriendlyName := ARemembered.FriendlyName;
   AInfo.InstanceID   := ARemembered.InstanceID;
   AInfo.Addressable  := PortNameIsAddressable(AInfo.PortName);
   Result := pmOffline;
end;

end.
