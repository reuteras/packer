#!/bin/bash -eux

export DEBIAN_FRONTEND=noninteractive

# Disable daily apt unattended updates.
echo 'APT::Periodic::Enable "0";' >>/etc/apt/apt.conf.d/10periodic

# Don't require password for kali user
echo "kali        ALL=(ALL)       NOPASSWD: ALL" >>/etc/sudoers
sed -i "s/^.*requiretty/#Defaults requiretty/" /etc/sudoers

# Install git and open-vm-tools. The arm64 VM is built with QEMU, where the
# installer does not add the VMware tools by itself.
apt-get -y update
apt-get -o Dpkg::Options::="--force-confnew" -yq dist-upgrade
apt-get -y install \
    bc \
    fuse3 \
    git \
    open-vm-tools \
    open-vm-tools-desktop
