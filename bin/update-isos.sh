#!/bin/bash
# Update the pinned ISO versions and SHA256s in the variables files.
#
# Usage: bin/update-isos.sh <debian|kali|ubuntu>
#
# debian also updates packer-parrot, which installs from the same ISOs.
# The checksums come from the SHA256SUMS file of the distribution, after its
# signature has been checked against the key in bin/keys.
# Prints a Markdown summary of the changes; prints nothing if up to date.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KEYS="$ROOT/bin/keys"

usage() {
	echo "Usage: $0 <debian|kali|ubuntu>" >&2
	exit 1
}

[[ $# -eq 1 ]] || usage
DISTRO="$1"

# Per distribution: ISO name (VERSION and ARCH are replaced), regex for the
# versions to consider, folder with SHA256SUMS per architecture, name of the
# signature file and the variables files per architecture.
case "$DISTRO" in
debian)
	NAME="debian-VERSION-ARCH-netinst.iso"
	# Stay on Debian 13; a new major version needs changes in the templates.
	VERSION_RE='13\.[0-9]+\.[0-9]+'
	SUMS_AMD64="https://cdimage.debian.org/debian-cd/current/amd64/iso-cd"
	SUMS_ARM64="https://cdimage.debian.org/debian-cd/current/arm64/iso-cd"
	SIGNATURE="SHA256SUMS.sign"
	FILES_AMD64=(packer-debian/variables-debian.pkr.hcl packer-parrot/variables-parrot.pkr.hcl)
	FILES_ARM64=(packer-debian/variables-debian-arm.pkr.hcl packer-parrot/variables-parrot-arm.pkr.hcl)
	;;
kali)
	NAME="kali-linux-VERSION-installer-ARCH.iso"
	VERSION_RE='[0-9]{4}\.[0-9]+[a-z]?'
	SUMS_AMD64="https://cdimage.kali.org/current"
	SUMS_ARM64="$SUMS_AMD64"
	SIGNATURE="SHA256SUMS.gpg"
	FILES_AMD64=(packer-kali/variables-kali.pkr.hcl)
	FILES_ARM64=(packer-kali/variables-kali-arm.pkr.hcl)
	;;
ubuntu)
	NAME="ubuntu-VERSION-live-server-ARCH.iso"
	VERSION_RE='24\.04(\.[0-9]+)*'
	SUMS_AMD64="https://releases.ubuntu.com/24.04"
	SUMS_ARM64="https://cdimage.ubuntu.com/releases/24.04/release"
	SIGNATURE="SHA256SUMS.gpg"
	FILES_AMD64=(packer-ubuntu/variables-ubuntu-2404.pkr.hcl)
	FILES_ARM64=(packer-ubuntu/variables-ubuntu-2404-arm.pkr.hcl)
	;;
*) usage ;;
esac

tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
export GNUPGHOME="$tmp_dir/gnupg"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --import "$KEYS/$DISTRO.asc"

fetch() { curl --fail --silent --show-error --location --retry 3 --output "$2" "$1"; }

# Regex that matches the ISO name for version regex $1 and architecture $2.
iso_regex() {
	local regex="${NAME//./\\.}"
	regex="${regex/VERSION/($1)}"
	echo "${regex/ARCH/$2}"
}

# Print "<version> <sha256>" of the newest ISO for architecture $1 in folder $2.
latest_iso() {
	local arch="$1" sums="$tmp_dir/SHA256SUMS-$1" regex newest
	fetch "$2/SHA256SUMS" "$sums"
	fetch "$2/$SIGNATURE" "$sums.sig"
	if ! gpg --batch --verify "$sums.sig" "$sums" 2>"$tmp_dir/gpg.log"; then
		cat "$tmp_dir/gpg.log" >&2
		echo "Bad signature on $2/SHA256SUMS" >&2
		return 1
	fi
	regex=$(iso_regex "$VERSION_RE" "$arch")
	# Lines are "<sha256>  <file>" or "<sha256> *<file>".
	newest=$(sed -nE "s/^([0-9a-f]{64}) [ *]$regex\$/\2 \1/p" "$sums" | sort -V | tail -n1)
	if [[ -z "$newest" ]]; then
		echo "No $DISTRO ISO for $arch matches $regex in $2/SHA256SUMS" >&2
		return 1
	fi
	echo "$newest"
}

current_version() { sed -nE "s|.*/$(iso_regex "$VERSION_RE" "$2")\".*|\1|p" "$ROOT/$1" | head -n1; }
current_sha256() { sed -nE 's/^iso_checksum_[a-z0-9_]+ *= *"(sha256:)?([0-9a-f]{64})"$/\2/p' "$ROOT/$1"; }

# True if version $2 is newer than $1.
is_newer() { [[ "$1" != "$2" && "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" == "$2" ]]; }

# Set version $3 and SHA256 $4 in file $1, which has version $2.
set_iso() {
	local file="$ROOT/$1" tmp="$tmp_dir/variables"
	sed -E \
		-e "/https:/s/${2//./\\.}/$3/g" \
		-e "s/^(iso_checksum_[a-z0-9_]+ *= *\"(sha256:)?)[0-9a-f]{64}\"/\1$4\"/" \
		"$file" >"$tmp"
	cat "$tmp" >"$file"
}

amd64=$(latest_iso amd64 "$SUMS_AMD64")
arm64=$(latest_iso arm64 "$SUMS_ARM64")
version="${amd64% *}"
if [[ "$version" != "${arm64% *}" ]]; then
	echo "Newest $DISTRO ISOs differ (amd64 $version, arm64 ${arm64% *}); waiting." >&2
	exit 0
fi

update_file() {
	local file="$1" arch="$2" sha256="$3" old_version old_sha256 url
	old_version=$(current_version "$file" "$arch")
	old_sha256=$(current_sha256 "$file")
	if [[ -z "$old_version" || -z "$old_sha256" ]]; then
		echo "Could not read the current ISO from $file" >&2
		return 1
	fi
	if [[ "$old_version" == "$version" && "$old_sha256" != "$sha256" ]]; then
		echo "SHA256 of $DISTRO $version $arch is not the one in $file" >&2
		return 1
	fi
	is_newer "$old_version" "$version" || return 0
	set_iso "$file" "$old_version" "$version" "$sha256"
	# The first URL must work; the Debian archive URL does so later.
	url=$(grep -oE 'https://[^"]+\.iso' "$ROOT/$file" | head -n1)
	curl --fail --silent --show-error --location --retry 3 --head --output /dev/null "$url"
	echo "- \`$file\`: \`$old_version\` → \`$version\`"
}

for file in "${FILES_AMD64[@]}"; do
	update_file "$file" amd64 "${amd64#* }"
done
for file in "${FILES_ARM64[@]}"; do
	update_file "$file" arm64 "${arm64#* }"
done
