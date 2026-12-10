$ErrorActionPreference = 'Stop'

# Packer attaches the VMware Tools ISO as a CD (tools_mode = "attach"). The
# Windows DVD also has a setup.exe, so look for the Tools upgrader instead.
$cd = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType = 5' |
    Where-Object { Test-Path (Join-Path "$($_.DeviceID)\" 'VMwareToolsUpgrader.exe') } |
    Select-Object -First 1
if (-not $cd) { throw 'VMware Tools CD was not found.' }

# Older Tools ISOs have setup64.exe; current, 64-bit only ones have setup.exe.
$setup = Join-Path "$($cd.DeviceID)\" 'setup64.exe'
if (-not (Test-Path $setup)) { $setup = Join-Path "$($cd.DeviceID)\" 'setup.exe' }
$installer = Start-Process -FilePath $setup -ArgumentList '/S /v"/qn REBOOT=ReallySuppress"' -Wait -PassThru
if ($installer.ExitCode -notin 0, 3010) {
    throw "VMware Tools installation failed with exit code $($installer.ExitCode)."
}
