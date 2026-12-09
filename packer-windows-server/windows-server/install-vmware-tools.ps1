$ErrorActionPreference = 'Stop'

$isoPath = $env:VMWARE_TOOLS_ISO
$disk = Mount-DiskImage -ImagePath $isoPath -PassThru
try {
    $volume = $disk | Get-Volume
    $setup = Join-Path "$($volume.DriveLetter):\" 'setup64.exe'
    $installer = Start-Process -FilePath $setup -ArgumentList '/S /v"/qn REBOOT=ReallySuppress"' -Wait -PassThru
    if ($installer.ExitCode -notin 0, 3010) {
        throw "VMware Tools installation failed with exit code $($installer.ExitCode)."
    }
} finally {
    Dismount-DiskImage -ImagePath $isoPath
}
Remove-Item -LiteralPath $isoPath
