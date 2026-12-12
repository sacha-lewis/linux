#!/usr/bin/env bash
# Installs: Obsidian (notes)
# How:      Flatpak from Flathub (md.obsidian.Obsidian), system-wide.
#           Adds the Flathub remote first if it's missing. Aurora has no
#           recipe for it, so Flatpak is first in the install source order.
#           The Flatpak can already read and write your home folder, so
#           vaults anywhere under ~ work without extra permissions.
# Check:    `flatpak info md.obsidian.Obsidian` - if it succeeds, Obsidian is
#           already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
set -euo pipefail

APP_ID="md.obsidian.Obsidian"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "obsidian: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "obsidian: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "obsidian: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "obsidian: installed"
