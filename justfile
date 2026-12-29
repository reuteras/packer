set windows-shell := ["pwsh", "-NoLogo", "-NoProfile", "-Command"]

# List the recipes
default:
    @just --list

# Build all Linux VMs for this machine, one at a time
[unix]
build-all:
    scripts/build-all.sh

# Build all Linux VMs for this machine, one at a time
[windows]
build-all:
    pwsh -NoProfile -ExecutionPolicy Bypass -File scripts/build-all.ps1
