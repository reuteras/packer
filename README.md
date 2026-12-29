# Packer

<img src="assets/logo.png" alt="packer icon" width="96">

This repo contains scripts and configuration to build virtual machines on macOS, Windows and Linux with the help of packer and VMware. At the moment I don't have a macOS machine with an Intel processor so those scripts are not tested.

## Instructions on macOS (Apple Silicon)

The arm64 VMs are built with QEMU (hvf) and converted to VMware Fusion VMs. Install the dependencies with Homebrew:

```bash
brew install just packer qemu
```

Then build and install a VM from its folder, for example REMnux:

```bash
cd packer-ubuntu
just build-remnux-arm-qemu
just install
```

Available recipes (run `just --list` in a folder to see them):

- packer-debian: `build-debian-arm-qemu`, `build-arkime-arm-qemu`, `build-malcolm-arm-qemu`
- packer-kali: `build-kali-arm-qemu`
- packer-parrot: `build-parrot-arm-qemu`
- packer-ubuntu: `build-ubuntu-2404-arm-qemu`, `build-remnux-arm-qemu`, `build-sift-arm-qemu`

Each build ends with `scripts/qcow2-to-fusion.sh`, which converts the disk to VMDK, writes a `.vmx` and takes an `Installed` snapshot. `just install` moves the VM to `~/Virtual Machines.localized` and opens it in Fusion.

The Arkime VM has the disk, memory and scripts for [Arkime](https://arkime.com/), but not Arkime itself, since the installer asks for an admin password and a MaxMind key. Start it in the VM with:

```bash
cd ~/remnux-tools
make install-arkime
```

## Instructions on Windows

Install VMware Workstation 17.6 or later, [packer][pai], [just][just] and git, for example with **winget**. Run the following in a Windows Terminal:

```powershell
winget install Git.Git Casey.Just Hashicorp.Packer
```

Make sure `packer`, `just` and `vmrun` (*C:\Program Files\VMware\VMware Workstation*) are in the Path. PowerShell 7 (`pwsh`) is required.

Then start a new terminal, check out the repo and configure some defaults (VM and shared folder locations; the directories must exist).

```powershell
git clone https://github.com/reuteras/packer.git
cd packer
<editor> defaults.ps1
```

Build a VM from its folder with just:

```powershell
cd packer-debian
just build-debian
```

Available recipes on Windows (amd64): `packer-debian`: `build-debian`, `packer-kali`: `build-kali`, `packer-parrot`: `build-parrot`, `packer-ubuntu`: `build-ubuntu-2404`, `build-remnux`, `build-sift`.

Each recipe runs `scripts/build-vm.ps1`, which runs `packer init` and `packer build`, moves the VM to the folder set in *defaults.ps1*, adds the shared folders, takes a `Secure` snapshot and opens the VM.

## Instructions on Linux

Install VMware Workstation Pro 17.6 or later, [packer][pai] and [just][just] (`vmrun` and `vmware` must end up on your `$PATH`; the Workstation installer normally puts them in `/usr/bin`).

Then check out the repo and configure some defaults (VM and shared folder locations; the directories must exist).

```bash
git clone https://github.com/reuteras/packer.git
cd packer
<editor> defaults.sh
```

Build a VM from its folder with just:

```bash
cd packer-debian
just build-debian
```

Available recipes on Linux (amd64): `packer-debian`: `build-debian`, `packer-kali`: `build-kali`, `packer-parrot`: `build-parrot`, `packer-ubuntu`: `build-ubuntu-2404`, `build-remnux`, `build-sift`.

Each recipe runs `scripts/build-vm.sh`, which runs `packer init` and `packer build`, moves the VM to the folder set in *defaults.sh*, adds the shared folders, takes a `Secure` snapshot and opens the VM. This mirrors the Windows flow (`build-vm.ps1`), just with `vmrun -T ws` / `vmware` invoked from bash instead of PowerShell.

See the [Parrot Linux build notes](packer-parrot/README.md) for the install method and guest credentials.

## Build all Linux VMs

Run `just build-all` in the top folder to build every Linux VM for your machine, one at a time. It goes on if a build fails and ends with a summary.

- macOS builds the eight arm64 VMs. Move them to Fusion with `just install` in each folder. VMs that are already in the Fusion VM folder, or built but not yet installed, are skipped.
- Windows and Linux build the six amd64 VMs and skip those that already exist in the VM folder.

Run it again to build only the missing VMs. To rebuild a VM, remove its folder first or run its own recipe on macOS.

Building all of them takes a long time and a lot of disk space. Windows Server is not included.

## Windows Server with IIS on VMware Workstation

The `packer-windows-server` recipes build x64 Windows Server 2022 and 2025
Standard Evaluation with Desktop Experience on Windows and Linux x64 hosts.
They install VMware Tools and IIS, check that the default site returns HTTP
200, then move and open the VM using the Workstation defaults above. Sign in
as `Administrator` and open `http://localhost/` in the guest to see the IIS
welcome page.

The VM stays at the patch level of the ISO. Windows Setup does not download
updates, and a local policy turns off automatic updates. To patch the VM, run
`reg delete HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU /v NoAutoUpdate /f`
in the guest, then use Windows Update.

Packer downloads the x64 English Evaluation ISO from Microsoft and verifies it
against the SHA-256 pinned for that release. Use VMware Workstation 17.6 or
later and a current Packer release. The Workstation installation must include
the Windows VMware Tools ISO.

Under EFI the Windows ISO waits for "Press any key to boot from CD or DVD",
and Packer's key presses do not reach that prompt. Before each build the
scripts therefore make a copy of the ISO that boots with Microsoft's
`efisys_noprompt.bin` instead, and cache it as `packer_cache/*-noprompt.iso`
(about 8 GB). The first build installs the tools for this if they are missing:

- Windows: `oscdimg` from the Windows ADK Deployment Tools, installed with
  `winget install Microsoft.WindowsADK` (Windows asks for administrator rights).
- Linux: `7z` and `genisoimage`, installed with `apt-get` or `dnf` through `sudo`.
  Packer also needs `xorriso` on your PATH to create the unattended setup CD.

The VM runs headless during the build. Open its `.vmx` in the
`packer-windows-server/windows-server` folder in Workstation to watch the install.

- [Windows Server 2022 Evaluation](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2022)
- [Windows Server 2025 Evaluation](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2025)

Run either recipe from `packer-windows-server`:

```text
just build-windows-server-2022
just build-windows-server-2025
```

Sign in as `Administrator` with the default password `password`. Windows
Setup relaxes the guest's local password policy when this password is used.
To choose a stronger password, set `PKR_VAR_administrator_password` before
running the recipe. Custom passwords must be 12 to 127 printable ASCII
characters and include uppercase, lowercase, a digit, and punctuation.
The generated setup CD contains the password during the build.
WinRM accepts unencrypted traffic during the build because Packer's NTLM
transport does not encrypt messages. The build disables the WinRM service
before shutdown. If you start WinRM again, first run
`Set-Item WSMan:\localhost\Service\AllowUnencrypted $false` in the guest.

The keyboard layout defaults to Swedish, both in Windows Setup and in the
installed system. To use another layout, set `PKR_VAR_keyboard_layout` to its
input locale, for example `en-US`.

To reuse a local copy of the same ISO, set `PKR_VAR_iso_url` to its absolute
path. For a different ISO of the same release and edition, also set
`PKR_VAR_iso_checksum` to its SHA-256 in `sha256:<64 hex digits>` format.

## Windows for DFIR

My Windows VMs for DFIR are built in a separate project, [dfirws](https://github.com/reuteras/dfirws).

## FAQ

### Secure Boot blocks vmmon/vmnet on Linux

If `vmware.service` fails to start (`systemctl status vmware` shows "Virtual machine monitor - failed" and/or "Virtual ethernet - failed") and Secure Boot is enabled (`mokutil --sb-state`), the kernel is refusing to load the unsigned `vmmon`/`vmnet` modules VMware built for your kernel.
Sign them with your own key and enroll it via MOK. This is a one-time setup, but the modules must be re-signed after every kernel upgrade that rebuilds them.

```bash
sudo -i bash
mkdir -p /root/module-signing
cd /root/module-signing
openssl req -new -x509 -newkey rsa:2048 -keyout MOK.priv -outform DER -out MOK.der -nodes -days 36500 -subj "/CN=VMware module signing key/"
mokutil --import MOK.der          # sets an enrollment password
reboot
```

At boot, the blue MokManager screen appears -> "Enroll MOK" -> enter the password -> confirm.

After reboot, check that the installed kernel headers actually match the **running** kernel - if a kernel update landed at the same reboot (common with unattended-upgrades), they won't, `sign-file` won't exist yet, and VMware won't have built `vmmon.ko`/`vmnet.ko` for the new kernel either:

```bash
uname -r                                     # running kernel
dpkg -l | grep linux-headers                 # must include a line matching `uname -r`
sudo apt install linux-headers-$(uname -r)   # if it's missing
sudo vmware-modconfig --console --install-all # rebuilds vmmon.ko/vmnet.ko for this kernel
```

Then sign and load the (now present, matching) modules:

```bash
sudo /usr/src/linux-headers-$(uname -r)/scripts/sign-file sha256 \
  /root/module-signing/MOK.priv /root/module-signing/MOK.der /lib/modules/$(uname -r)/misc/vmmon.ko
sudo /usr/src/linux-headers-$(uname -r)/scripts/sign-file sha256 \
  /root/module-signing/MOK.priv /root/module-signing/MOK.der /lib/modules/$(uname -r)/misc/vmnet.ko

sudo modprobe vmmon vmnet
sudo systemctl start vmware
```

## ISO updates

The ISO versions and checksums are pinned in the `variables-*.pkr.hcl` files. The *Update ISOs* workflow runs daily and opens a pull request when Debian (also used by Parrot), Kali or Ubuntu 24.04 has a new release. It checks the signature of the `SHA256SUMS` file with the keys in *bin/keys*.

To do the same locally, run `bin/update-isos.sh debian`, `kali` or `ubuntu`. The Windows Server ISOs are updated by hand.

`bin/update-isos.sh` and `bin/update-sift.sh` have unit tests in *tests/*, run in CI with [bats](https://github.com/bats-core/bats-core). They stub `curl`, `gpg` and `gh`, and also check that the script can still read the pinned versions in the real files. They need GNU tools, so run them on Linux with `just test` or `bats tests/`.

## Bugs

There will be bugs so please file a report when you find them.

## Support

<a href="https://www.buymeacoffee.com/reuteras" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" style="height: 60px !important;width: 217px !important;" ></a>

  [pai]: https://www.packer.io/downloads
  [just]: https://github.com/casey/just
