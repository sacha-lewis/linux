#!/usr/bin/env bash
# Installs: LocalSend (send files to nearby devices over the local network)
# How:      Flatpak from Flathub (org.localsend.localsend_app), system-wide.
#           Adds the Flathub remote first if it's missing. Aurora has no
#           recipe for it, so Flatpak is first in the install source order.
# Check:    `flatpak info org.localsend.localsend_app` - if it succeeds,
#           LocalSend is already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
#
# Firewall: LocalSend receives on port 53317 (TCP and UDP). Aurora's default
#           firewall zone (FedoraWorkstation) already allows it, so nothing is
#           changed here. If devices don't see each other, check that both are
#           on the same network, that it isn't a guest Wi-Fi (these often block
#           devices from each other), and that no VPN is blocking local traffic.
set -euo pipefail

APP_ID="org.localsend.localsend_app"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "localsend: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "localsend: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "localsend: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "localsend: installed"
