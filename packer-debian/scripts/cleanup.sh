#!/bin/bash -eux

# Delete unneeded files.
rm -f "$HOME"/*.sh
rm -f "$HOME"/examples.desktop
# remnux-tools logs to ~/.cache of the build user (/tmp in older versions).
rm -f /home/*/.cache/remnux-tools.log /tmp/remnux-tools.log

# Remove unneeded packages
apt-get remove -y gnome-initial-setup

# Clean
sudo DEBIAN_FRONTEND=noninteractive apt-get -yqq autoremove
sudo apt-get autoclean
sudo apt-get clean

if [[ $(df / | grep "/" | awk '{print $4}') -ge $((50*1024*1024)) ]]; then
    echo "Disk larger then limit - not zeroing disk."
else
    echo "Start zero of disk"
    dd if=/dev/zero of="$HOME/zero" conv=fsync
    sleep 1
    sync
    rm -f "$HOME"/zero
    # Add `sync` so Packer doesn't quit too early, before the large file is deleted.
    sync
fi
