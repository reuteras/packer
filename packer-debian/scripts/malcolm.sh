#!/bin/bash -eux

cd /home/user
git clone https://github.com/reuteras/malir.git
cd malir
./install.sh
./tools.sh
