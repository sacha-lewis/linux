#!/usr/bin/env bash
# Sets up: Virtual Machine Manager (virt-manager), the app to create and open
#           virtual machines, ready to use. It doesn't create a VM or download
#           an ISO.
# How:      the app and everything behind it (QEMU, libvirt) are already in the
#           Aurora DX image. This checks they're there, then turns on the
#           libvirt services and the default VM network if they're off.
# Check:    the app is there, the services are on, and the default network is
#           running and starts by itself. If so, nothing is changed.
# Sudo:     only if a libvirt service is off. You must be in the libvirt group
#           (README step 4).
#
# To create a VM: download an ISO, open "Virtual Machine Manager" from the app
# menu, then File -> New Virtual Machine -> Local install media.
set -euo pipefail

SOCKETS=(virtqemud.socket virtnetworkd.socket virtstoraged.socket virtnodedevd.socket)
export LIBVIRT_DEFAULT_URI="qemu:///system"

for cmd in virt-manager virsh qemu-system-x86_64; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "virt-manager: $cmd not found; it comes with Aurora DX (README step 4)" >&2
        exit 1
    fi
done

if ! id -nG | grep -qw libvirt; then
    echo "virt-manager: you're not in the libvirt group (README step 4), or need to log out and back in" >&2
    exit 1
fi

changed=false

for socket in "${SOCKETS[@]}"; do
    if ! systemctl is-enabled --quiet "$socket" || ! systemctl is-active --quiet "$socket"; then
        echo "virt-manager: turning on $socket"
        sudo systemctl enable --now "$socket"
        changed=true
    fi
done

# Read first, so a libvirt error stops the script here.
active="$(virsh net-list --name)"
autostart="$(virsh net-list --all --autostart --name)"
if ! grep -qx default <<<"$active"; then
    echo "virt-manager: starting the default network"
    virsh net-start default
    changed=true
fi
if ! grep -qx default <<<"$autostart"; then
    virsh net-autostart default
    changed=true
fi

if [[ "$changed" == false ]]; then
    echo "virt-manager: already installed"
else
    echo "virt-manager: ready; open Virtual Machine Manager from the app menu"
fi
