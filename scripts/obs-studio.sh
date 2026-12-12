#!/usr/bin/env bash
# Installs: OBS Studio (screen recording and streaming)
# How:      Flatpak from Flathub (com.obsproject.Studio, published by the OBS
#           project), system-wide. Adds the Flathub remote first if it's
#           missing. Aurora has no recipe for it, so Flatpak is first in the
#           install source order.
# Check:    `flatpak info com.obsproject.Studio` - if it succeeds, OBS Studio
#           is already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
set -euo pipefail

APP_ID="com.obsproject.Studio"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "obs-studio: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "obs-studio: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "obs-studio: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "obs-studio: installed"
