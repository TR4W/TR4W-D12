"""The small virtual disk of the full-disk case (bench_full_disk.py; issue 311).

The guest's UI worker is a limited user and cannot run diskpart, so the WORKSTATION
makes and removes the disk over the administrator's SSH session, around the case:

   python tools/gui_test/full_disk_volume.py --cleanup   # remove a leftover disk

THE ONE DISK THIS EVER TOUCHES is the file VHD below, at letter DRIVE. Both ends are
checked before anything is removed or filled: the workstation's scripts compare the
attached image's own path and its volume's letter, label and size, and attach() writes
VHD into the marker file only when DRIVE is on that image. The guest side fills a volume
only after volume_guard() has read back the letter, label, size and that marker.
"""

import argparse
import os
import shutil
from pathlib import Path

DRIVE = "V:"
LABEL = "TR4WFULL"
SIZE_MB = 96
SIZE_CAP = 128 * 1024 * 1024
MARKER = "TR4W-FULL-DISK-TEST-VOLUME.txt"
FILLER = "FILLER.bin"
FOLDER = r"C:\TR4W-Test\fulldisk"
VHD = FOLDER + r"\tr4w-fulldisk.vhd"

# Stops only a TR4W started from the test volume, detaches only VHD, deletes it.
CLEANUP = r"""
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
Get-CimInstance Win32_Process -Filter "Name='tr4w_fpc.exe'" |
   Where-Object {$_.CommandLine -like '*DRIVE\runs\*'} | ForEach-Object {Stop-Process -Id $_.ProcessId -Force}
if(Test-Path -LiteralPath 'VHD'){
   $image=Get-DiskImage -ImagePath (Resolve-Path -LiteralPath 'VHD').ProviderPath
   if($image.ImagePath -ne 'VHD'){throw "Not the test disk: $($image.ImagePath)"}
   if($image.Attached){
      $disk=$image | Get-Disk
      if($disk.Size -gt CAP){throw 'The attached disk is not the test size'}
      foreach($v in @($disk | Get-Partition -ErrorAction SilentlyContinue | Get-Volume)){
         $named=$v.FileSystemLabel -eq 'LABEL' -and (!$v.DriveLetter -or [string]$v.DriveLetter -eq 'LETTER')
         # An attach that stopped half way leaves no label and no letter.
         if(!$named -and ($v.FileSystemLabel -or $v.DriveLetter)){throw "Not the test volume: $($v.DriveLetter) $($v.FileSystemLabel)"}
      }
      Set-Content -LiteralPath 'FOLDER\detach.txt' -Encoding Ascii -Value @('select vdisk file="VHD"','detach vdisk')
      $said = diskpart /s 'FOLDER\detach.txt' | Out-String
      if($LASTEXITCODE -ne 0){throw "detach failed: $said"}
   }
   $deadline=(Get-Date).AddSeconds(20)
   while(Test-Path -LiteralPath 'VHD'){
      try{Remove-Item -LiteralPath 'VHD' -Force}catch{if((Get-Date) -gt $deadline){throw}; Start-Sleep -Milliseconds 500}
   }
}
if(Get-Volume | Where-Object {$_.FileSystemLabel -eq 'LABEL'}){throw 'A volume labelled LABEL is still attached'}
if(Test-Path -LiteralPath 'FOLDER'){Remove-Item -LiteralPath 'FOLDER' -Recurse -Force}
'clean'
"""

# Formatted BEFORE it gets its letter, so nothing sees an unformatted drive.
ATTACH = r"""
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
if(Get-PSDrive -Name 'LETTER' -ErrorAction SilentlyContinue){throw 'Drive DRIVE is in use'}
New-Item -ItemType Directory -Force 'FOLDER' | Out-Null
Set-Content -LiteralPath 'FOLDER\attach.txt' -Encoding Ascii -Value @(
   'create vdisk file="VHD" maximum=SIZE type=fixed','select vdisk file="VHD"','attach vdisk',
   'create partition primary','format fs=ntfs label=LABEL quick','assign letter=LETTER')
$said = diskpart /s 'FOLDER\attach.txt' | Out-String
if($LASTEXITCODE -ne 0){throw "attach failed: $said"}
$deadline=(Get-Date).AddSeconds(20)
while(!(Test-Path -LiteralPath 'DRIVE\') -and (Get-Date) -lt $deadline){Start-Sleep -Milliseconds 250}
$volume=Get-Volume -DriveLetter 'LETTER'
if($volume.FileSystemLabel -ne 'LABEL' -or $volume.Size -gt CAP){throw 'DRIVE is not the test volume'}
$image=Get-DiskImage -ImagePath 'VHD'
if($image.ImagePath -ne 'VHD' -or (Get-Partition -DriveLetter 'LETTER').DiskNumber -ne ($image | Get-Disk).Number){throw 'DRIVE is not on the test disk'}
Set-Content -LiteralPath 'DRIVE\MARKER' -Encoding Ascii -Value 'VHD'
icacls 'DRIVE\' /grant 'gui-test:(OI)(CI)M' | Out-Null
if($LASTEXITCODE -ne 0){throw 'icacls failed'}
"attached $($image.ImagePath), $($image.Size) bytes, as DRIVE $($volume.FileSystemLabel), $($volume.Size) bytes, $($volume.SizeRemaining) free"
"""


def script(template):
   for name, value in (("DRIVE\\MARKER", DRIVE + "\\" + MARKER), ("DRIVE", DRIVE), ("LETTER", DRIVE[0]), ("LABEL", LABEL), ("FOLDER", FOLDER),
      ("VHD", VHD), ("SIZE", str(SIZE_MB)), ("CAP", str(SIZE_CAP))):
      template = template.replace(name, value)
   return template


def attach(host):
   from vm_run import remote
   detach(host)
   return remote(host, script(ATTACH))


def detach(host):
   """Safe when there is nothing to remove; run before AND after the case."""
   from vm_run import remote
   return remote(host, script(CLEANUP))


def volume_guard():
   """Guest side: DRIVE is the test volume and nothing else, or this raises."""
   import win32api
   root = DRIVE + "\\"
   label = win32api.GetVolumeInformation(root)[0]
   total = shutil.disk_usage(root).total
   if DRIVE.upper() == os.environ["SystemDrive"].upper() or label != LABEL or total > SIZE_CAP \
         or Path(root, MARKER).read_text(encoding="ascii").strip() != VHD:
      raise RuntimeError("Refusing to fill %s: label %r, %d bytes" % (DRIVE, label, total))
   return total


def free_bytes():
   return shutil.disk_usage(DRIVE + "\\").free


def fill():
   """Append to the filler until not one more byte fits. Returns the facts."""
   total = volume_guard()
   before, written, chunk = free_bytes(), 0, 1024 * 1024
   handle = os.open(DRIVE + "\\" + FILLER, os.O_WRONLY | os.O_CREAT | os.O_APPEND | os.O_BINARY)
   try:
      while chunk and written <= SIZE_CAP:
         try:
            count = os.write(handle, b"\xA5" * chunk)
         except OSError:
            count = 0
         written += count
         if count < chunk:
            chunk //= 2
   finally:
      os.close(handle)
   return {"total": total, "free_before": before, "written": written, "free_after": free_bytes()}


def empty():
   volume_guard()
   Path(DRIVE + "\\" + FILLER).unlink()
   return {"free_after": free_bytes()}


def main():
   parser = argparse.ArgumentParser(description=__doc__)
   parser.add_argument("--host", default="tr4w-gui-test")
   parser.add_argument("--cleanup", action="store_true", required=True)
   print(detach(parser.parse_args().host))


if __name__ == "__main__":
   main()
