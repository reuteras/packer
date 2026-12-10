# Runs from the PACKER CD in the specialize pass of Windows Setup (see
# Autounattend.xml.pkrtpl). Lives in a script because a RunSynchronousCommand
# path may be at most 259 characters.
param([switch]$AllowDefaultPassword)

$ErrorActionPreference = "Stop"

# Stage the WinRM configuration for the end of Windows Setup.
$scripts = Join-Path $env:WINDIR "Setup\Scripts"
New-Item -ItemType Directory -Path $scripts -Force | Out-Null
Copy-Item (Join-Path $PSScriptRoot "SetupComplete.cmd") -Destination $scripts -Force

if ($AllowDefaultPassword) {
    # Allow the repository's default lab password.
    $database = Join-Path $env:TEMP "packer-password.sdb"
    & secedit.exe /configure /db $database /cfg (Join-Path $PSScriptRoot "LabPasswordPolicy.inf") /areas SECURITYPOLICY
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
