# shellcheck shell=bash
# Make a copy of a Windows installation ISO that boots without "Press any key to
# boot from CD or DVD". Packer cannot reliably answer that prompt under EFI, so
# the Windows Server builds boot this copy instead.
# Sourced by build-vm.sh (--no-prompt-iso). Progress goes to stderr; stdout is the result.

hcl_string() {
    sed -nE "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*\"([^\"]+)\".*/\1/p" "$1" | head -n 1
}

ensure_iso_tools() {
    # 7z reads the UDF file system of the Windows ISO; genisoimage writes UDF,
    # which the 7 GB install.wim needs.
    if command -v 7z > /dev/null && command -v genisoimage > /dev/null && command -v isoinfo > /dev/null; then
        return
    fi
    echo "Installing 7z and genisoimage (needs sudo)..." >&2
    if command -v apt-get > /dev/null; then
        sudo apt-get update >&2 && sudo apt-get install -y p7zip-full genisoimage >&2
    elif command -v dnf > /dev/null; then
        sudo dnf install -y p7zip p7zip-plugins genisoimage >&2
    else
        echo "Install 7z and genisoimage with your package manager, then rerun." >&2
        return 1
    fi
}

find_windows_iso() {
    # Reuse a matching ISO in the cache (Packer's own download included) before downloading.
    local url="$1" sha256="$2" cache_dir="$3" target candidate
    target="$cache_dir/$(basename "${url%%\?*}")"
    for candidate in "$target" "$cache_dir"/*.iso; do
        [[ -f "$candidate" && "$candidate" != *-noprompt.iso ]] || continue
        echo "Checking $candidate" >&2
        if [[ "$(sha256sum "$candidate" | cut -d' ' -f1)" == "$sha256" ]]; then
            echo "$candidate"
            return
        fi
    done

    echo "Downloading $url" >&2
    curl --fail --location --output "$target.part" "$url" >&2
    if [[ "$(sha256sum "$target.part" | cut -d' ' -f1)" != "$sha256" ]]; then
        rm -f "$target.part"
        echo "SHA-256 of $url does not match $sha256." >&2
        return 1
    fi
    mv -f "$target.part" "$target"
    echo "$target"
}

new_noprompt_iso() {
    # Prints a Packer variables file that sets iso_url and iso_checksum to the copy.
    local var_file="$1" cache_dir="$2" url sha256 iso iso_vars source work label hash
    url="$(hcl_string "$var_file" default_iso_url)"
    sha256="$(hcl_string "$var_file" default_iso_checksum)"
    sha256="${sha256#sha256:}"
    sha256="${sha256,,}"
    if [[ -z "$url" || -z "$sha256" ]]; then
        echo "default_iso_url or default_iso_checksum not found in $var_file" >&2
        return 1
    fi

    mkdir -p "$cache_dir"
    cache_dir="$(cd "$cache_dir" && pwd)"
    iso="$cache_dir/${sha256:0:16}-noprompt.iso"
    iso_vars="$iso.pkrvars.hcl"
    if [[ -f "$iso" && -f "$iso_vars" ]]; then
        echo "Using $iso" >&2
        echo "$iso_vars"
        return
    fi

    ensure_iso_tools
    source="$(find_windows_iso "$url" "$sha256" "$cache_dir")"

    echo "Creating $iso without the boot prompt" >&2
    work="$(mktemp -d "$cache_dir/noprompt.XXXXXX")"
    label="$(isoinfo -d -i "$source" | sed -n 's/^Volume id: //p')"
    7z x -y -xr'![BOOT]' -o"$work" "$source" >&2
    # BIOS boots etfsboot.com, EFI boots efisys_noprompt.bin.
    genisoimage -allow-limited-size -iso-level 2 -udf -joliet -D -N -relaxed-filenames -quiet \
        -V "$label" \
        -b boot/etfsboot.com -no-emul-boot -boot-load-seg 0x07C0 -boot-load-size 8 \
        -eltorito-alt-boot -e efi/microsoft/boot/efisys_noprompt.bin -no-emul-boot \
        -o "$iso.part" "$work" >&2
    rm -rf "$work"

    hash="$(sha256sum "$iso.part" | cut -d' ' -f1)"
    mv -f "$iso.part" "$iso"
    # Written last, so an interrupted run is redone next time.
    printf 'iso_url      = "%s"\niso_checksum = "sha256:%s"\n' "$iso" "$hash" > "$iso_vars"
    echo "$iso_vars"
}
