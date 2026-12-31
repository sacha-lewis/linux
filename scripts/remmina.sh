#!/usr/bin/env bash
# Installs: Remmina (remote desktop client: RDP, VNC, SSH)
# How:      Flatpak from Flathub (org.remmina.Remmina), system-wide; the RDP
#           plugin is included. Adds the Flathub remote first if it's missing.
#           Aurora has no recipe for it, so Flatpak is first in the install
#           source order.
# Check:    `flatpak info org.remmina.Remmina` - if it succeeds, Remmina is
#           already installed and nothing is changed.
# Sudo:     not needed (flatpak may ask for your password via polkit).
#
# Troubleshooting: RDP to a Windows PC rejects a correct password
#   Symptom: Remmina keeps asking for the password, and its log
#            (`journalctl --user | grep ERRCONNECT`) shows
#            ERRCONNECT_LOGON_FAILURE.
#   Cause:   Windows is set to allow only Windows Hello sign-in (PIN, face,
#            fingerprint) for Microsoft accounts.
#   Fix:     on the Windows PC, Settings > Accounts > Sign-in options, turn off
#            "For improved security, only allow Windows Hello sign-in for
#            Microsoft accounts on this device". Lock the PC and sign in once
#            with the password (not the PIN). It can take a few minutes to work.
#   Remmina: username is the Microsoft account email, domain blank, and the
#            password is the account's password; the PIN never works over RDP.
set -euo pipefail

APP_ID="org.remmina.Remmina"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "remmina: already installed"
    exit 0
fi

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "remmina: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

echo "remmina: installing $APP_ID from Flathub"
flatpak install -y --noninteractive flathub "$APP_ID"
echo "remmina: installed"
