$ErrorActionPreference = 'Stop'

$result = Install-WindowsFeature -Name Web-Server -IncludeManagementTools
if (-not $result.Success) {
    throw "IIS installation failed with exit code $($result.ExitCode)."
}

$response = Invoke-WebRequest -Uri 'http://localhost/' -UseBasicParsing -TimeoutSec 30
if ($response.StatusCode -ne 200) {
    throw "The default IIS site returned HTTP $($response.StatusCode)."
}
Write-Output 'IIS default site returned HTTP 200.'

# WinRM allows unencrypted traffic for the build (see SetupComplete.cmd). Do not
# run it in the finished VM. Changing that setting now would break Packer's
# shutdown command, so only the startup type changes and the current
# connection stays usable.
Set-Service -Name WinRM -StartupType Disabled
