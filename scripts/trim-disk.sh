#!/bin/bash -eux
# Release deleted blocks to the host. The QEMU templates set disk_discard to
# unmap, so the space is left out when the disk is converted to VMDK.
# Run last, after cleanup.

sync
fstrim --all --verbose
