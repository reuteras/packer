#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

keyring_deb="$(mktemp)"
trap 'rm -f "$keyring_deb"' EXIT
curl --fail --silent --show-error --location \
    https://deb.parrot.sh/parrot/pool/main/p/parrot-archive-keyring/parrot-archive-keyring_2024.12_all.deb \
    --output "$keyring_deb"
dpkg -i "$keyring_deb"

# Bootstrap APT before parrot-core installs the distribution configuration.
cat > /etc/apt/sources.list.d/parrot-bootstrap.sources <<'EOF'
Types: deb
URIs: https://deb.parrot.sh/parrot/
Suites: echo
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/parrot-archive-keyring.gpg
EOF

cat > /etc/apt/preferences.d/parrot-bootstrap <<'EOF'
Package: *
Pin: release a=echo
Pin-Priority: 600
EOF

apt-get update
apt-get -y -o Dpkg::Options::=--force-confold --allow-downgrades install parrot-core parrot-archive-keyring base-files/echo
rm /etc/apt/sources.list.d/parrot-bootstrap.sources /etc/apt/preferences.d/parrot-bootstrap

apt-get update
apt-get -y -o Dpkg::Options::=--force-confold install \
    parrot-interface parrot-desktop-kde network-manager open-vm-tools open-vm-tools-desktop
systemctl enable NetworkManager.service
grep -qx 'ID=parrot' /etc/os-release
