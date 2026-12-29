#!/usr/bin/env bats
# Tests for bin/update-sift.sh. Each test runs the script on a copy of
# packer-ubuntu/scripts/sift.sh, with a stub gh: `gh api` runs the script's
# real jq filter on release lists from $RELEASES, and `gh release download`
# copies files from $ASSETS. Nothing reaches the network.

REPO="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"

setup() {
	RELEASES="$BATS_TEST_TMPDIR/releases"
	ASSETS="$BATS_TEST_TMPDIR/assets"
	export RELEASES ASSETS
	mkdir -p "$RELEASES" "$ASSETS" "$BATS_TEST_TMPDIR/stubs"
	export SIFT_SCRIPT="$BATS_TEST_TMPDIR/sift.sh"
	cp "$REPO/packer-ubuntu/scripts/sift.sh" "$SIFT_SCRIPT"
	cp "$SIFT_SCRIPT" "$BATS_TEST_TMPDIR/sift.sh.orig"

	SIFT_CURRENT=$(sed -n 's/^SIFT_VERSION="\(.*\)"$/\1/p' "$SIFT_SCRIPT")
	CAST_CURRENT=$(sed -n 's/^CAST_VERSION="\(.*\)"$/\1/p' "$SIFT_SCRIPT")
	# By default both are up to date.
	releases teamdfir/sift-saltstack "$SIFT_CURRENT:30"
	releases ekristen/cast "v$CAST_CURRENT:30"

	cat >"$BATS_TEST_TMPDIR/stubs/gh" <<'EOF'
#!/bin/bash
case "$1 $2" in
"api repos/"*)
	repo="${2#repos/}"
	repo="${repo%%/releases*}"
	[[ "$3" == --jq ]] || { echo "gh stub: expected --jq" >&2; exit 2; }
	jq -r "$4" "$RELEASES/${repo//\//_}.json"
	;;
"release download")
	shift 2
	tag="$1" dir=""
	shift
	while [[ $# -gt 0 ]]; do
		case "$1" in
		-D) dir="$2"; shift ;;
		esac
		shift
	done
	cp "$ASSETS/$tag/"* "$dir/"
	;;
*)
	echo "gh stub: unexpected $*" >&2
	exit 2
	;;
esac
EOF
	chmod +x "$BATS_TEST_TMPDIR/stubs/gh"
	PATH="$BATS_TEST_TMPDIR/stubs:$PATH"
}

# releases <repo> <tag>:<days old>[:prerelease|draft]...: the release list
# `gh api repos/<repo>/releases` returns.
releases() {
	local repo="$1" spec tag days kind published json="["
	shift
	for spec in "$@"; do
		IFS=: read -r tag days kind <<<"$spec"
		published=$(date -u -d "$days days ago" +%Y-%m-%dT%H:%M:%SZ)
		json+="{\"tag_name\":\"$tag\",\"published_at\":\"$published\","
		json+="\"prerelease\":$([[ $kind == prerelease ]] && echo true || echo false),"
		json+="\"draft\":$([[ $kind == draft ]] && echo true || echo false)},"
	done
	echo "${json%,}]" >"$RELEASES/${repo//\//_}.json"
}

# cast_assets <tag>: the two .deb files and a checksums.txt that matches them.
cast_assets() {
	local dir="$ASSETS/$1" arch
	mkdir -p "$dir"
	for arch in arm64 amd64; do
		echo "cast $1 $arch" >"$dir/cast-$1-linux-$arch.deb"
	done
	(cd "$dir" && sha256sum cast-*.deb >checksums.txt)
}

sha256_of() { sha256sum "$ASSETS/$1/cast-$1-linux-$2.deb" | cut -d' ' -f1; }

unchanged() { diff "$BATS_TEST_TMPDIR/sift.sh.orig" "$SIFT_SCRIPT"; }

@test "up to date prints nothing and changes nothing" {
	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "SIFT: takes the newest stable release past the cooldown" {
	releases teamdfir/sift-saltstack \
		"$SIFT_CURRENT:60" \
		"v2099.01.01:10" \
		"v2099.02.01:3" \
		"v2099.03.01:20:prerelease" \
		"v2099.04.01:20:draft" \
		"v2099.05.01-rc1:20"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	grep -qx 'SIFT_VERSION="v2099.01.01"' "$SIFT_SCRIPT"
	[ "${#lines[@]}" -eq 1 ]
	[[ "$output" == "- SIFT: \`$SIFT_CURRENT\` → \`v2099.01.01\`"* ]]
	[[ "$output" == *"compare/$SIFT_CURRENT...v2099.01.01)"* ]]
	grep -qx "CAST_VERSION=\"$CAST_CURRENT\"" "$SIFT_SCRIPT"
}

@test "SIFT: COOLDOWN_DAYS=0 takes a release from today" {
	releases teamdfir/sift-saltstack "$SIFT_CURRENT:60" "v2099.01.01:0"

	COOLDOWN_DAYS=0 run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	grep -qx 'SIFT_VERSION="v2099.01.01"' "$SIFT_SCRIPT"
}

@test "SIFT: an older release is not a downgrade" {
	releases teamdfir/sift-saltstack "v2000.01.01:60"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "cast: updates the version and both SHA256s from checksums.txt" {
	releases ekristen/cast "v$CAST_CURRENT:60" "v99.0.0:10"
	cast_assets v99.0.0

	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	grep -qx 'CAST_VERSION="99.0.0"' "$SIFT_SCRIPT"
	grep -qx "CAST_SHA256_ARM64=\"$(sha256_of v99.0.0 arm64)\"" "$SIFT_SCRIPT"
	grep -qx "CAST_SHA256_AMD64=\"$(sha256_of v99.0.0 amd64)\"" "$SIFT_SCRIPT"
	[[ "$output" == *"- cast: \`$CAST_CURRENT\` → \`99.0.0\`"* ]]
	grep -qx "SIFT_VERSION=\"$SIFT_CURRENT\"" "$SIFT_SCRIPT"
}

@test "cast: a checksum that does not match the download fails" {
	releases ekristen/cast "v99.0.0:10"
	cast_assets v99.0.0
	echo "tampered" >"$ASSETS/v99.0.0/cast-v99.0.0-linux-amd64.deb"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -ne 0 ]
	unchanged
}

@test "cast: a missing checksum fails" {
	releases ekristen/cast "v99.0.0:10"
	cast_assets v99.0.0
	sed -i '/arm64/d' "$ASSETS/v99.0.0/checksums.txt"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -ne 0 ]
	unchanged
}

@test "cast: a tag that is not vX.Y.Z is ignored" {
	releases ekristen/cast "v$CAST_CURRENT:60" "v99.0.0-beta.1:10" "nightly:10"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 0 ]
	[ -z "$output" ]
	unchanged
}

@test "a sift.sh without the pinned versions fails" {
	sed -i '/^SIFT_VERSION=/d' "$SIFT_SCRIPT"

	run "$REPO/bin/update-sift.sh"
	[ "$status" -eq 1 ]
	[[ "$output" == *"Could not read current versions"* ]]
}
