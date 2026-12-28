# Parrot Linux

Both targets install Debian 13 from a checksummed netinst ISO and add Parrot
Echo packages from the signed Parrot APT archive. They build a KDE desktop
with the full Parrot tool set (`parrot-tools-full`), VMware guest tools and
SSH.

| Guest | Host | Recipe |
| --- | --- | --- |
| arm64 | Apple Silicon macOS with QEMU and VMware Fusion | `just build-parrot-arm-qemu` |
| amd64 | x86-64 Windows or Linux with VMware Workstation | `just build-parrot` |

Run the recipe from `packer-parrot`. On macOS, run `just install` after the
build to move the VM into your Fusion library and open it. On Windows and
Linux, the recipe installs the VM using the repository's Workstation
defaults. See the [repository setup instructions](../README.md) for host
dependencies and configuration.

Sign in as `user` with the initial password `password`. Use a private VM
network while using these credentials.
