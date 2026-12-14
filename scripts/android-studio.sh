#!/usr/bin/env bash
# Installs: Android Studio (Google's IDE for Android app development)
# How:      Flatpak from Flathub (com.google.AndroidStudio), system-wide.
#           Adds the Flathub remote first if it's missing. Aurora has no
#           recipe for it, so Flatpak is first in the install source order.
# Check:    `flatpak info com.google.AndroidStudio` - if it succeeds, Android
#           Studio is already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
set -euo pipefail

APP_ID="com.google.AndroidStudio"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "android-studio: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "android-studio: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "android-studio: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "android-studio: installed"
