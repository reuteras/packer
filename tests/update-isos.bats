#!/usr/bin/env bats
# Tests for bin/update-isos.sh. Each test runs the script on a copy of the
# variables files, with stub curl and gpg: curl serves files from $SERVE (the
# URL without https:// is the path) and gpg accepts or rejects every
# signature. Nothing reaches the network.

REPO="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

OLD_AMD64="3770c7a54890f7574a68a8b402e553806a81d6bccfb379554caad3a9a857931e"
OLD_ARM64="f4e05f67b5c74e3ff7b24c2a8f889960f9eb31fe0c1ac8513d27d5656958b6b3"
NEW_AMD64="1111111111111111111111111111111111111111111111111111111111111111"
NEW_ARM64="2222222222222222222222222222222222222222222222222222222222222222"
DEBIAN_AMD64="cdimage.debian.org/debian-cd/current/amd64/iso-cd"
DEBIAN_ARM64="cdimage.debian.org/debian-cd/current/arm64/iso-cd"
DEBIAN_FILES=(
	packer-debian/variables-debian.pkr.hcl
	packer-debian/variables-debian-arm.pkr.hcl
	packer-parrot/variables-parrot.pkr.hcl
	packer-parrot/variables-parrot-arm.pkr.hcl
)

setup() {
	ROOT="$BATS_TEST_TMPDIR/repo"
	SERVE="$BATS_TEST_TMPDIR/serve"
	CURL_LOG="$BATS_TEST_TMPDIR/curl.log"
	export SERVE CURL_LOG
	mkdir -p "$ROOT/bin/keys" "$SERVE" "$BATS_TEST_TMPDIR/stubs"
	cp "$REPO/bin/update-isos.sh" "$ROOT/bin/"
	touch "$ROOT/bin/keys/"{debian,kali,ubuntu}.asc
	(cd "$REPO" && cp --parents packer-*/variables-*.pkr.hcl "$ROOT/")
	cp -R "$ROOT" "$BATS_TEST_TMPDIR/original"

	cat >"$BATS_TEST_TMPDIR/stubs/curl" <<'EOF'
#!/bin/bash
out="" url="" head=0
while [[ $# -gt 0 ]]; do
	case "$1" in
	--output) out="$2"; shift ;;
	--head) head=1 ;;
	https://*) url="$1" ;;
	esac
	shift
done
echo "$url" >>"$CURL_LOG"
file="$SERVE/${url#https://}"
if [[ $head -eq 1 ]]; then
	exit 0
fi
[[ -f "$file" ]] || { echo "curl: (22) 404 $url" >&2; exit 22; }
cp "$file" "$out"
EOF
	cat >"$BATS_TEST_TMPDIR/stubs/gpg" <<'EOF'
#!/bin/bash
for arg in "$@"; do
	if [[ "$arg" == --verify ]]; then
		exit "${GPG_VERIFY_STATUS:-0}"
	fi
done
exit 0
EOF
	chmod +x "$BATS_TEST_TMPDIR/stubs/"*
	PATH="$BATS_TEST_TMPDIR/stubs:$PATH"
}

# serve <folder> <signature file> <line>...: SHA256SUMS with these lines.
serve() {
	local folder="$SERVE/$1" signature="$2"
	shift 2
	mkdir -p "$folder"
	printf '%s\n' "$@" >"$folder/SHA256SUMS"
	touch "$folder/$signature"
}

unchanged() {
	diff -r "$BATS_TEST_TMPDIR/original" "$ROOT"
}

@test "usage without a distribution" {
	run "$ROOT/bin/update-isos.sh"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Usage:"* ]]
}

@test "unknown distribution" {
	run "$ROOT/bin/update-isos.sh" fedora
	[ "$status" -eq 1 ]
	[[ "$output" == *"Usage:"* ]]
}

@test "debian: a newer ISO updates every variables file, Parrot included" {
	# 14.x is a new major version, which the templates are not ready for.
	serve "$DEBIAN_AMD64" SHA256SUMS.sign \
		"$OLD_AMD64  debian-13.8.0-amd64-netinst.iso" \
		"$NEW_AMD64  debian-13.9.0-amd64-netinst.iso" \
		"3333333333333333333333333333333333333333333333333333333333333333  debian-14.0.0-amd64-netinst.iso" \
		"4444444444444444444444444444444444444444444444444444444444444444  debian-13.9.0-amd64-DVD-1.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign \
		"$NEW_ARM64 *debian-13.9.0-arm64-netinst.iso"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -eq 0 ]
	[ "${#lines[@]}" -eq 4 ]
	for file in "${DEBIAN_FILES[@]}"; do
		[[ "$output" == *"\`$file\`: \`13.8.0\` → \`13.9.0\`"* ]]
		[ "$(grep -c '13\.8\.0' "$ROOT/$file")" -eq 0 ]
		[ "$(grep -c 'debian-13\.9\.0-' "$ROOT/$file")" -eq 2 ]
	done
	grep -q "\"$NEW_AMD64\"" "$ROOT/packer-debian/variables-debian.pkr.hcl"
	grep -q "\"$NEW_AMD64\"" "$ROOT/packer-parrot/variables-parrot.pkr.hcl"
	grep -q "\"$NEW_ARM64\"" "$ROOT/packer-debian/variables-debian-arm.pkr.hcl"
	grep -q "\"$NEW_ARM64\"" "$ROOT/packer-parrot/variables-parrot-arm.pkr.hcl"
	# The first URL of each file is checked.
	grep -qx "https://$DEBIAN_AMD64/debian-13.9.0-amd64-netinst.iso" "$CURL_LOG"
	grep -qx "https://$DEBIAN_ARM64/debian-13.9.0-arm64-netinst.iso" "$CURL_LOG"
}

@test "debian: up to date prints nothing and changes nothing" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$OLD_AMD64  debian-13.8.0-amd64-netinst.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$OLD_ARM64  debian-13.8.0-arm64-netinst.iso"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "debian: the same version with another SHA256 fails" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$NEW_AMD64  debian-13.8.0-amd64-netinst.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$OLD_ARM64  debian-13.8.0-arm64-netinst.iso"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -ne 0 ]
	[[ "$output" == *"is not the one in packer-debian/variables-debian.pkr.hcl"* ]]
	unchanged
}

@test "debian: a bad signature fails before anything changes" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$NEW_AMD64  debian-13.9.0-amd64-netinst.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$NEW_ARM64  debian-13.9.0-arm64-netinst.iso"

	GPG_VERIFY_STATUS=1 run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -ne 0 ]
	[[ "$output" == *"Bad signature on https://$DEBIAN_AMD64/SHA256SUMS"* ]]
	unchanged
}

@test "debian: a missing signature file fails" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$NEW_AMD64  debian-13.9.0-amd64-netinst.iso"
	rm "$SERVE/$DEBIAN_AMD64/SHA256SUMS.sign"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -ne 0 ]
	unchanged
}

@test "debian: waits while amd64 and arm64 differ" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$NEW_AMD64  debian-13.9.0-amd64-netinst.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$OLD_ARM64  debian-13.8.0-arm64-netinst.iso"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -eq 0 ]
	[[ "$output" == *"Newest debian ISOs differ (amd64 13.9.0, arm64 13.8.0); waiting."* ]]
	unchanged
}

@test "debian: no matching ISO fails" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$NEW_AMD64  debian-14.0.0-amd64-netinst.iso"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$NEW_ARM64  debian-14.0.0-arm64-netinst.iso"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -ne 0 ]
	[[ "$output" == *"No debian ISO for amd64 matches"* ]]
	unchanged
}

@test "ubuntu: an update keeps the sha256: prefix" {
	serve releases.ubuntu.com/24.04 SHA256SUMS.gpg \
		"$NEW_AMD64 *ubuntu-24.04.10-live-server-amd64.iso" \
		"$OLD_AMD64 *ubuntu-24.04.9-live-server-amd64.iso"
	serve cdimage.ubuntu.com/releases/24.04/release SHA256SUMS.gpg \
		"$NEW_ARM64 *ubuntu-24.04.10-live-server-arm64.iso"

	run "$ROOT/bin/update-isos.sh" ubuntu
	[ "$status" -eq 0 ]
	# sort -V: 24.04.10 is newer than 24.04.9.
	grep -q "^iso_checksum_ubuntu = \"sha256:$NEW_AMD64\"$" "$ROOT/packer-ubuntu/variables-ubuntu-2404.pkr.hcl"
	grep -q 'ubuntu-24\.04\.10-live-server-amd64\.iso' "$ROOT/packer-ubuntu/variables-ubuntu-2404.pkr.hcl"
	grep -q "^iso_checksum_ubuntu_2404_arm *= \"$NEW_ARM64\"$" "$ROOT/packer-ubuntu/variables-ubuntu-2404-arm.pkr.hcl"
}

@test "kali: a newer ISO updates both the folder and the file name" {
	serve cdimage.kali.org/current SHA256SUMS.gpg \
		"$NEW_AMD64  kali-linux-2027.1-installer-amd64.iso" \
		"$NEW_ARM64  kali-linux-2027.1-installer-arm64.iso"

	run "$ROOT/bin/update-isos.sh" kali
	[ "$status" -eq 0 ]
	grep -q 'base-images/kali-2027\.1/kali-linux-2027\.1-installer-amd64\.iso' "$ROOT/packer-kali/variables-kali.pkr.hcl"
	grep -q 'base-images/kali-2027\.1/kali-linux-2027\.1-installer-arm64\.iso' "$ROOT/packer-kali/variables-kali-arm.pkr.hcl"
	grep -q "\"$NEW_AMD64\"" "$ROOT/packer-kali/variables-kali.pkr.hcl"
	grep -q "\"$NEW_ARM64\"" "$ROOT/packer-kali/variables-kali-arm.pkr.hcl"
}

# The checks against the real variables files: if they change in a way the
# script can no longer read, these fail. Each serves the version and SHA256
# that the files pin now, which must be reported as up to date.

# current <file>: "<sha256>  <ISO file name>" as pinned in the file.
current() {
	local sha iso
	sha=$(grep -oE '[0-9a-f]{64}' "$ROOT/$1" | head -n1)
	iso=$(grep -oE '[^/"]+\.iso' "$ROOT/$1" | head -n1)
	echo "$sha  $iso"
}

@test "the real debian and parrot files are read correctly" {
	serve "$DEBIAN_AMD64" SHA256SUMS.sign "$(current packer-debian/variables-debian.pkr.hcl)"
	serve "$DEBIAN_ARM64" SHA256SUMS.sign "$(current packer-debian/variables-debian-arm.pkr.hcl)"

	run "$ROOT/bin/update-isos.sh" debian
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "the real kali files are read correctly" {
	serve cdimage.kali.org/current SHA256SUMS.gpg \
		"$(current packer-kali/variables-kali.pkr.hcl)" \
		"$(current packer-kali/variables-kali-arm.pkr.hcl)"

	run "$ROOT/bin/update-isos.sh" kali
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "the real ubuntu files are read correctly" {
	serve releases.ubuntu.com/24.04 SHA256SUMS.gpg "$(current packer-ubuntu/variables-ubuntu-2404.pkr.hcl)"
	serve cdimage.ubuntu.com/releases/24.04/release SHA256SUMS.gpg \
		"$(current packer-ubuntu/variables-ubuntu-2404-arm.pkr.hcl)"

	run "$ROOT/bin/update-isos.sh" ubuntu
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}
