#!/usr/bin/env bash
# Run packer init and packer validate for every template with the variables
# file its just recipe uses. Builds nothing.
#
# Usage: bin/validate.sh [template folder ...], e.g. packer-debian/debian
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
export CHECKPOINT_DISABLE="${CHECKPOINT_DISABLE:-1}"

# The Windows Server template needs the VMware Tools ISO that Workstation
# installs. Validation only checks that the file exists, so use an empty one.
tools_iso="$(mktemp)"
trap 'rm -f "$tools_iso"' EXIT
export PKR_VAR_vmware_tools_iso="$tools_iso"

# <template folder>:<base in variables-<base>.pkr.hcl>
TARGETS=(
    packer-debian/debian:debian
    packer-debian/debian-arm-qemu:debian-arm
    packer-debian/arkime-arm-qemu:debian-arm
    packer-debian/malcolm-arm-qemu:debian-arm
    packer-kali/kali:kali
    packer-kali/kali-arm-qemu:kali-arm
    packer-parrot/parrot:parrot
    packer-parrot/parrot-arm-qemu:parrot-arm
    packer-ubuntu/ubuntu-2404:ubuntu-2404
    packer-ubuntu/remnux:ubuntu-2404
    packer-ubuntu/sift:ubuntu-2404
    packer-ubuntu/ubuntu-2404-arm-qemu:ubuntu-2404-arm
    packer-ubuntu/remnux-arm-qemu:ubuntu-2404-arm
    packer-ubuntu/sift-arm-qemu:ubuntu-2404-arm
    packer-windows-server/windows-server:windows-server-2022
    packer-windows-server/windows-server:windows-server-2025
)

validate() {
    local folder="$1" base="$2" template
    template="$(basename "$folder").pkr.hcl"
    (
        cd "$folder" &&
            packer init "$template" &&
            packer validate -var-file "../variables-$base.pkr.hcl" "$template"
    )
}

failed=0

# A template that is missing from the list must not go unchecked.
for template in packer-*/*/*.pkr.hcl; do
    if [[ " ${TARGETS[*]}" != *" $(dirname "$template"):"* ]]; then
        echo "$template is not in TARGETS in bin/validate.sh" >&2
        failed=1
    fi
done

for target in "${TARGETS[@]}"; do
    folder="${target%%:*}"
    base="${target#*:}"
    if [[ $# -gt 0 && " $* " != *" $folder "* ]]; then
        continue
    fi
    echo "== $folder ($base)"
    validate "$folder" "$base" || failed=1
done

exit "$failed"
