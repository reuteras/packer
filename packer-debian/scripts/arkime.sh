#!/bin/bash -eux
# Only fetch the installer. remnux-tools/bin/setup-arkime.sh asks for an Arkime
# admin password and a MaxMind key, so it is run by hand in the finished VM.

cd /home/user
git clone https://github.com/reuteras/remnux-tools.git
