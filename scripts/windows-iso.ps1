# Make a copy of a Windows installation ISO that boots without "Press any key to
# boot from CD or DVD". Packer cannot reliably answer that prompt under EFI, so
# the Windows Server builds boot this copy instead.
# Dot-sourced by build-vm.ps1 (-NoPromptIso). Expects vmware-lib.ps1 to be loaded.

function Get-HclString($Path, $Name) {
    $match = Select-String -Path $Path -Pattern "^\s*$Name\s*=\s*`"([^`"]+)`"" | Select-Object -First 1
    if (-not $match) { throw "$Name not found in $Path" }
    return $match.Matches[0].Groups[1].Value
}

function Get-Oscdimg {
    # oscdimg is part of the Windows ADK Deployment Tools.
    $command = Get-Command oscdimg.exe -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }

    $oscdimg = Join-Path ${env:ProgramFiles(x86)} "Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe"
    if (-not (Test-Path $oscdimg)) {
        Write-Host "oscdimg not found. Installing the Windows ADK Deployment Tools with winget (Windows asks for administrator rights)..." -ForegroundColor Yellow
        Invoke-Native "winget" @(
            "install", "--id", "Microsoft.WindowsADK", "--exact",
            "--accept-package-agreements", "--accept-source-agreements",
            "--override", "/quiet /norestart /features OptionId.DeploymentTools"
        ) | Out-Host
        if (-not (Test-Path $oscdimg)) { throw "oscdimg is still missing after installing the Windows ADK ($oscdimg)." }
    }
    # Also lets Packer use oscdimg for its unattended setup CD.
    $env:PATH = "$(Split-Path $oscdimg);$env:PATH"
    return $oscdimg
}

function Get-WindowsIso($Url, $Sha256, $CacheDir) {
    # Reuse a matching ISO in the cache (Packer's own download included) before downloading.
    $target = Join-Path $CacheDir ([IO.Path]::GetFileName(([Uri]$Url).AbsolutePath))
    $candidates = @($target) + @(Get-ChildItem $CacheDir -Filter *.iso |
        Where-Object Name -notlike "*-noprompt.iso" | ForEach-Object FullName) | Select-Object -Unique
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) {
            Write-Host "Checking $candidate"
            if ((Get-FileHash $candidate -Algorithm SHA256).Hash -eq $Sha256) { return $candidate }
        }
    }

    Write-Host "Downloading $Url"
    Invoke-Native "curl.exe" @("--fail", "--location", "--output", "$target.part", $Url) | Out-Host
    if ((Get-FileHash "$target.part" -Algorithm SHA256).Hash -ne $Sha256) {
        Remove-Item "$target.part"
        throw "SHA-256 of $Url does not match $Sha256."
    }
    Move-Item -Force "$target.part" $target
    return $target
}

function New-NoPromptIso {
    # Returns a Packer variables file that sets iso_url and iso_checksum to the copy.
    param([string]$VarFile, [string]$CacheDir)

    $url = Get-HclString $VarFile "default_iso_url"
    $sha256 = (Get-HclString $VarFile "default_iso_checksum") -replace "^sha256:", ""

    New-Item -ItemType Directory -Force $CacheDir | Out-Null
    $CacheDir = (Resolve-Path $CacheDir).Path
    $iso = Join-Path $CacheDir "$($sha256.Substring(0, 16).ToLowerInvariant())-noprompt.iso"
    $isoVars = "$iso.pkrvars.hcl"
    if ((Test-Path $iso) -and (Test-Path $isoVars)) {
        Write-Host "Using $iso"
        return $isoVars
    }

    $oscdimg = Get-Oscdimg
    $source = Get-WindowsIso $url $sha256 $CacheDir

    Write-Host "Creating $iso without the boot prompt"
    $mount = Mount-DiskImage -ImagePath $source -Access ReadOnly -PassThru
    try {
        $volume = $mount | Get-Volume
        $root = "$($volume.DriveLetter):\"
        # BIOS boots etfsboot.com, EFI boots efisys_noprompt.bin; UDF holds the >4 GB install.wim.
        Invoke-Native $oscdimg @(
            "-m", "-o", "-u2", "-udfver102", "-l$($volume.FileSystemLabel)",
            "-bootdata:2#p0,e,b${root}boot\etfsboot.com#pEF,e,b${root}efi\microsoft\boot\efisys_noprompt.bin",
            $root, "$iso.part"
        ) | Out-Host
    } finally {
        Dismount-DiskImage -ImagePath $source | Out-Null
    }

    $hash = (Get-FileHash "$iso.part" -Algorithm SHA256).Hash.ToLowerInvariant()
    Move-Item -Force "$iso.part" $iso
    # Written last, so an interrupted run is redone next time.
    Set-Content -Path $isoVars -Value @(
        "iso_url      = `"$($iso -replace '\\', '/')`""
        "iso_checksum = `"sha256:$hash`""
    )
    return $isoVars
}
