#!/usr/bin/env bash
# Installs: Chromium (open-source browser that Chrome is built on)
# Purpose:  Kept vanilla, with no extensions, to test sites as customers see
#           them. Don't add extension scripts for it.
# How:      Flatpak from Flathub (org.chromium.Chromium), system-wide.
#           Adds the Flathub remote first if it's missing. Aurora has no
#           recipe for it, so Flatpak is first in the install source order.
# Check:    `flatpak info org.chromium.Chromium` - if it succeeds, Chromium is
#           already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
set -euo pipefail

APP_ID="org.chromium.Chromium"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "chromium: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "chromium: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "chromium: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "chromium: installed"
