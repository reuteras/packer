# Build all Linux VMs for this machine, one at a time, with the just recipes in
# the packer-* folders. Goes on if a build fails and ends with a summary.
# VMs that already exist in $VM_DIR are skipped.
# Keep the list in sync with the Linux list in build-all.sh.

$ErrorActionPreference = "Stop"
# A failed build is handled below, whatever the user's profile or version sets.
$PSNativeCommandUseErrorActionPreference = $false

Set-Location (Join-Path $PSScriptRoot "..")
. ./defaults.ps1

if (-not (Test-Path $VM_DIR)) {
    throw "VM directory $VM_DIR does not exist. Create it or edit defaults.ps1."
}

# <folder>/<recipe> = <VM folder in $VM_DIR>
$vms = [ordered]@{
    "packer-debian/build-debian"      = "Debian_64-bit"
    "packer-kali/build-kali"          = "Kali"
    "packer-parrot/build-parrot"      = "Parrot"
    "packer-ubuntu/build-ubuntu-2404" = "Ubuntu_24.04_64-bit"
    "packer-ubuntu/build-remnux"      = "REMnux_64-bit"
    "packer-ubuntu/build-sift"        = "SIFT_64-bit"
}

$summary = @()
$failed = 0
foreach ($recipe in $vms.Keys) {
    $target = Join-Path $VM_DIR $vms[$recipe]
    if (Test-Path $target) {
        $summary += "skipped  $recipe ($target exists)"
        continue
    }
    Write-Host "==> $recipe"
    $start = Get-Date
    & just $recipe
    if ($LASTEXITCODE -eq 0) {
        $result = "ok      "
    } else {
        $result = "FAILED  "
        $failed = 1
    }
    $minutes = [math]::Floor(((Get-Date) - $start).TotalMinutes)
    $summary += "$result $recipe ($minutes min)"
}

Write-Host "`nSummary:"
$summary | ForEach-Object { Write-Host $_ }
exit $failed
