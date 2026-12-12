#!/usr/bin/env bash
# Installs: Google Chrome
# How:      Flatpak from Flathub (com.google.Chrome), system-wide.
#           Adds the Flathub remote first if it's missing.
# Check:    `flatpak info com.google.Chrome` - if it succeeds, Chrome is
#           already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
set -euo pipefail

APP_ID="com.google.Chrome"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "chrome: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "chrome: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "chrome: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "chrome: installed"
