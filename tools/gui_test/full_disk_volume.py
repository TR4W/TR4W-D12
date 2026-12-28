"""The small virtual disk of the full-disk case (bench_full_disk.py; issue 311).

The guest's UI worker is a limited user and cannot run diskpart, so the WORKSTATION
makes and removes the disk over the administrator's SSH session, around the case:

   python tools/gui_test/full_disk_volume.py --cleanup   # remove a leftover disk

THE ONE DISK THIS EVER TOUCHES is the file VHD below, at letter DRIVE. Both ends are
checked before anything is removed or filled: the workstation's scripts compare the
attached image's own path and its volume's letter, label and size, and attach() writes
VHD into the marker file only when DRIVE is on that image. The guest side fills a volume
only after volume_guard() has read back the letter, label, size and that marker.
The cleanup refuses, and changes nothing, when it meets a file, a volume or a TR4W
process that it cannot prove is this test's own (test_full_disk_volume.py).
"""

import argparse
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

DRIVE = "V:"
LABEL = "TR4WFULL"
SIZE_MB = 96
SIZE_CAP = 128 * 1024 * 1024
MARKER = "TR4W-FULL-DISK-TEST-VOLUME.txt"
FILLER = "FILLER.bin"
ROOT = r"C:\TR4W-Test"
FOLDER = ROOT + r"\fulldisk"
IMAGE = "tr4w-fulldisk.vhd"
VHD = FOLDER + "\\" + IMAGE

# Is this TR4W one that the case itself started and left behind? Its exe is a staged
# copy under ROOT, its command line names a run on the test volume, and that run's
# own record (session.record_owned_process) holds this very process id and exe.
# Anything else on the volume makes the cleanup REFUSE; it is never stopped.
OWNED = r"""
function Test-OwnedProcess($process){
   $exe=[string]$process.ExecutablePath
   if($exe -notlike 'ROOT\*\app\tr4w_fpc.exe' -and $exe -ne 'ROOT\app\tr4w_fpc.exe'){return $false}
   if(!([string]$process.CommandLine -match '(?i)(?:^|["\s])LETTER:\\runs\\([A-Za-z0-9-]+)\\')){return $false}
   $record=Join-Path (Split-Path (Split-Path $exe)) ('runs\'+$Matches[1]+'\owned-process.json')
   if(!(Test-Path -LiteralPath $record -PathType Leaf)){return $false}
   $owner=Get-Content -LiteralPath $record -Raw | ConvertFrom-Json
   return ($owner.pid -eq $process.ProcessId) -and ($owner.executable -eq $exe)
}
"""

# Everything is checked before anything is changed: the folder holds only the files
# this module writes, the disk image and its volume are the test ones, and every TR4W
# on the volume is the case's own. Then, and only then: stop, detach, delete by name.
CLEANUP = OWNED + r"""
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
$known='IMAGE','attach.txt','detach.txt'
if(Test-Path -LiteralPath 'FOLDER'){
   foreach($item in Get-ChildItem -LiteralPath 'FOLDER' -Force){
      if($item.PSIsContainer -or $item.Name -notin $known){throw "Not a file of this test, nothing was removed: $($item.FullName)"}
   }
}
$labelled=@(Get-Volume | Where-Object {$_.FileSystemLabel -eq 'LABEL'})
if(!(Test-Path -LiteralPath 'VHD')){
   if($labelled.Count){throw 'A volume labelled LABEL is attached, and it is not on the test disk'}
}else{
   $image=Get-DiskImage -ImagePath (Resolve-Path -LiteralPath 'VHD').ProviderPath
   if($image.ImagePath -ne 'VHD'){throw "Not the test disk: $($image.ImagePath)"}
   if($image.Size -gt CAP){throw 'The disk image is not the test size'}
   if($image.Attached){
      $volumes=@($image | Get-Disk | Get-Partition -ErrorAction SilentlyContinue | Get-Volume)
      foreach($v in $volumes){
         $named=$v.FileSystemLabel -eq 'LABEL' -and (!$v.DriveLetter -or [string]$v.DriveLetter -eq 'LETTER')
         # An attach that stopped half way leaves no label and no letter.
         if(!$named -and ($v.FileSystemLabel -or $v.DriveLetter)){throw "Not the test volume: $($v.DriveLetter) $($v.FileSystemLabel)"}
      }
      if($volumes | Where-Object {[string]$_.DriveLetter -eq 'LETTER'}){
         if((Test-Path -LiteralPath 'DRIVE\MARKER') -and (Get-Content -LiteralPath 'DRIVE\MARKER' -Raw).Trim() -ne 'VHD'){throw 'The marker file names another disk'}
         $users=@(Get-CimInstance Win32_Process -Filter "Name='tr4w_fpc.exe'" | Where-Object {$_.CommandLine -like '*DRIVE\*'})
         foreach($p in $users){
            if(!(Test-OwnedProcess $p)){throw "Process $($p.ProcessId) uses the test volume and is not this test's own; nothing was stopped or removed"}
         }
         foreach($p in $users){Stop-Process -Id $p.ProcessId -Force}
      }
      Set-Content -LiteralPath 'FOLDER\detach.txt' -Encoding Ascii -Value @('select vdisk file="VHD"','detach vdisk')
      $said = diskpart /s 'FOLDER\detach.txt' | Out-String
      if($LASTEXITCODE -ne 0){throw "detach failed: $said"}
   }
   $deadline=(Get-Date).AddSeconds(20)
   while(Test-Path -LiteralPath 'VHD'){
      try{Remove-Item -LiteralPath 'VHD' -Force}catch{if((Get-Date) -gt $deadline){throw}; Start-Sleep -Milliseconds 500}
   }
   if(Get-Volume | Where-Object {$_.FileSystemLabel -eq 'LABEL'}){throw 'A volume labelled LABEL is still attached'}
}
if(Test-Path -LiteralPath 'FOLDER'){
   foreach($name in 'attach.txt','detach.txt'){
      if(Test-Path -LiteralPath ('FOLDER\'+$name)){Remove-Item -LiteralPath ('FOLDER\'+$name) -Force}
   }
   # Not recursive, and not Remove-Item: this fails on a folder that is not empty.
   [IO.Directory]::Delete('FOLDER')
}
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


def script(template, folder=FOLDER, root=ROOT):
   """folder and root: only the tests pass others."""
   for name, value in (("DRIVE\\MARKER", DRIVE + "\\" + MARKER), ("DRIVE", DRIVE), ("LETTER", DRIVE[0]), ("LABEL", LABEL), ("FOLDER", folder),
      ("VHD", folder + "\\" + IMAGE), ("IMAGE", IMAGE), ("ROOT", root), ("SIZE", str(SIZE_MB)), ("CAP", str(SIZE_CAP))):
      template = template.replace(name, value)
   return template


def run_on_guest(host, name, text):
   """Copy the script there and run it. It is too long for vm_run.remote, which
   sends a script inside the command line (8191 characters at most)."""
   guest = ROOT.replace("\\", "/") + "/full-disk-" + name + ".ps1"
   with tempfile.TemporaryDirectory() as folder:
      local = Path(folder) / (name + ".ps1")
      local.write_text(text, encoding="ascii")
      subprocess.run(["scp", "-q", "-o", "BatchMode=yes", "-o", "ConnectTimeout=60", str(local), host + ":" + guest],
         check=True, timeout=120)
   process = subprocess.run(["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=60", host,
      "powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", guest],
      capture_output=True, text=True, timeout=120)
   if process.returncode:
      raise RuntimeError(process.stdout + process.stderr)
   return process.stdout.strip()


def attach(host):
   detach(host)
   return run_on_guest(host, "attach", script(ATTACH))


def detach(host):
   """Safe when there is nothing to remove; run before AND after the case."""
   return run_on_guest(host, "cleanup", script(CLEANUP))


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


def give_back(count):
   """COUNT bytes of a filled volume free again."""
   volume_guard()
   filler = Path(DRIVE + "\\" + FILLER)
   os.truncate(filler, filler.stat().st_size - count)
   return {"free_after": free_bytes()}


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
