#!/usr/bin/env bash
# Build all Linux VMs for this machine, one at a time, with the just recipes in
# the packer-* folders. Goes on if a build fails and ends with a summary.
#
# macOS: arm64 VMs for Fusion, except those that are in the Fusion VM folder or
# built and waiting for "just install". Linux: amd64 VMs for Workstation, except
# those in $VM_DIR. Keep the Linux list in sync with build-all.ps1.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# <folder>/<recipe>:<VM folder>. On macOS the VM folder includes the template
# folder it is built in.
case "$(uname -s)" in
Darwin)
    # The folders that bin/install.sh moves VMs to.
    INSTALL_DIRS=("$HOME/Documents/Virtual Machines.localized" "$HOME/Virtual Machines.localized")
    VMS=(
        packer-debian/build-debian-arm-qemu:debian-arm-qemu/Debian_64-bit
        packer-debian/build-arkime-arm-qemu:debian-arm-qemu/Arkime_Debian_64-bit
        packer-debian/build-malcolm-arm-qemu:debian-arm-qemu/Malcolm_Debian_64-bit
        packer-kali/build-kali-arm-qemu:kali-arm-qemu/Kali_64-bit_arm
        packer-parrot/build-parrot-arm-qemu:parrot-arm-qemu/Parrot_64-bit_arm
        packer-ubuntu/build-ubuntu-2404-arm-qemu:ubuntu-2404-arm-qemu/Ubuntu_24.04_64-bit_arm
        packer-ubuntu/build-remnux-arm-qemu:ubuntu-2404-arm-qemu/REMnux_arm64
        packer-ubuntu/build-sift-arm-qemu:ubuntu-2404-arm-qemu/SIFT_arm64
    )
    ;;
Linux)
    # shellcheck source=/dev/null
    source defaults.sh
    if [[ ! -d "$VM_DIR" ]]; then
        echo "VM directory $VM_DIR does not exist. Create it or edit defaults.sh." >&2
        exit 1
    fi
    INSTALL_DIRS=("$VM_DIR")
    VMS=(
        packer-debian/build-debian:Debian_64-bit
        packer-kali/build-kali:Kali
        packer-parrot/build-parrot:Parrot
        packer-ubuntu/build-ubuntu-2404:Ubuntu_24.04_64-bit
        packer-ubuntu/build-remnux:REMnux_64-bit
        packer-ubuntu/build-sift:SIFT_64-bit
    )
    ;;
*)
    echo "Unsupported system: $(uname -s)" >&2
    exit 1
    ;;
esac

# Print why VM folder $2 of recipe $1 needs no build; fail if it does.
skip_reason() {
    local dir name="${2##*/}" output="${1%%/*}/$2"
    for dir in "${INSTALL_DIRS[@]}"; do
        if [[ -e "$dir/$name" ]]; then
            echo "$dir/$name exists"
            return 0
        fi
    done
    # qcow2-to-fusion.sh writes the .vmx after converting the disk, and then
    # removes the .qcow2.
    if [[ -f "$output/$name.vmx" && ! -e "$output/$name.qcow2" ]]; then
        echo "$output is built, run \"just install\" in ${1%%/*}"
        return 0
    fi
    return 1
}

# Ctrl-C stops everything, not only the current build.
trap 'echo "Interrupted." >&2; exit 130' INT

summary=""
failed=0
for vm in "${VMS[@]}"; do
    recipe="${vm%%:*}"
    if reason="$(skip_reason "$recipe" "${vm#*:}")"; then
        summary+="skipped  $recipe ($reason)"$'\n'
        continue
    fi
    echo "==> $recipe"
    start=$SECONDS
    if just "$recipe"; then
        result="ok      "
    else
        result="FAILED  "
        failed=1
    fi
    summary+="$result $recipe ($(((SECONDS - start) / 60)) min)"$'\n'
done

printf '\nSummary:\n%s' "$summary"
if [[ "$(uname -s)" == "Darwin" ]]; then
    echo "Run \"just install\" in a packer-* folder to move its VMs to Fusion."
fi
exit "$failed"
