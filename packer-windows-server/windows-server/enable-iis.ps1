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

# Keep the current connection for Packer's shutdown command.
Set-Service -Name WinRM -StartupType Disabled
