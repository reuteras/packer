#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
# Packer runs this with sudo -E, which keeps the build user's HOME. Package
# scripts such as the KDE sycoca trigger would then create a root-owned
# ~/.cache, which leaves the Plasma application menu empty.
export HOME=/root

keyring="$(mktemp)"
trap 'rm -f "$keyring"' EXIT
curl --fail --silent --show-error --location \
    https://deb.parrot.sh/parrot/misc/parrotsec.gpg --output "$keyring"
# The upstream key may be published as an ASCII-armored file.
gpg --batch --yes --dearmor --output /usr/share/keyrings/parrot-bootstrap.gpg "$keyring"

# Bootstrap APT before parrot-core installs the distribution configuration.
cat > /etc/apt/sources.list.d/parrot-bootstrap.sources <<'EOF'
Types: deb
URIs: https://deb.parrot.sh/parrot/
Suites: echo
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/parrot-bootstrap.gpg
EOF

cat > /etc/apt/preferences.d/parrot-bootstrap <<'EOF'
Package: *
Pin: release a=echo
Pin-Priority: 600
EOF

apt-get update
apt-get -y -o Dpkg::Options::=--force-confold --allow-downgrades install parrot-core parrot-archive-keyring base-files/echo
rm /etc/apt/sources.list.d/parrot-bootstrap.sources /etc/apt/preferences.d/parrot-bootstrap \
    /usr/share/keyrings/parrot-bootstrap.gpg

apt-get update
apt-get -y -o Dpkg::Options::=--force-confold install \
    parrot-interface parrot-desktop-kde parrot-tools-full \
    network-manager open-vm-tools open-vm-tools-desktop
systemctl enable NetworkManager.service

# Ship a fully patched VM: the netinst base and the Parrot packages above may
# lag behind the archive.
apt-get update
apt-get -y -o Dpkg::Options::=--force-confold dist-upgrade

grep -qx 'ID=parrot' /etc/os-release

# Remove downloaded packages to keep the VM small.
apt-get clean
