#!/usr/bin/env bash
# Build all Linux VMs for this machine, one at a time, with the just recipes in
# the packer-* folders. Goes on if a build fails and ends with a summary.
#
# macOS: arm64 VMs for Fusion. Linux: amd64 VMs for Workstation, except those
# that already exist in $VM_DIR. Keep the Linux list in sync with build-all.ps1.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# <folder>/<recipe>[:<VM folder in $VM_DIR>]
case "$(uname -s)" in
Darwin)
    VMS=(
        packer-debian/build-debian-arm-qemu
        packer-debian/build-arkime-arm-qemu
        packer-debian/build-malcolm-arm-qemu
        packer-kali/build-kali-arm-qemu
        packer-parrot/build-parrot-arm-qemu
        packer-ubuntu/build-ubuntu-2404-arm-qemu
        packer-ubuntu/build-remnux-arm-qemu
        packer-ubuntu/build-sift-arm-qemu
    )
    ;;
Linux)
    # shellcheck source=/dev/null
    source defaults.sh
    if [[ ! -d "$VM_DIR" ]]; then
        echo "VM directory $VM_DIR does not exist. Create it or edit defaults.sh." >&2
        exit 1
    fi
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

# Ctrl-C stops everything, not only the current build.
trap 'echo "Interrupted." >&2; exit 130' INT

summary=""
failed=0
for vm in "${VMS[@]}"; do
    recipe="${vm%%:*}"
    vm_dir_name=""
    [[ "$vm" == *:* ]] && vm_dir_name="${vm#*:}"
    if [[ -n "$vm_dir_name" && -e "$VM_DIR/$vm_dir_name" ]]; then
        summary+="skipped  $recipe ($VM_DIR/$vm_dir_name exists)"$'\n'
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
