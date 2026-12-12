#!/usr/bin/env bash
# Installs: Bitwarden password manager (Chrome extension)
# How:      Opens its Chrome Web Store page in Flatpak Chrome; you click
#           "Add to Chrome". The script waits up to 5 minutes for it to appear.
# Check:    the folder Extensions/nngceckbapebfimnlniiiahkandclblb exists in any Chrome profile under
#           ~/.var/app/com.google.Chrome/config/google-chrome/
# Needs:    chrome (put it before this line in the profile).
# Sudo:     not needed.
set -euo pipefail

NAME="chrome-extension-bitwarden"
EXT_ID="nngceckbapebfimnlniiiahkandclblb"
STORE_URL="https://chromewebstore.google.com/detail/bitwarden-password-manage/$EXT_ID"
CHROME_DIR="$HOME/.var/app/com.google.Chrome/config/google-chrome"

is_installed() {
    compgen -G "$CHROME_DIR/*/Extensions/$EXT_ID" >/dev/null
}

if is_installed; then
    echo "$NAME: already installed"
    exit 0
fi

if ! flatpak info com.google.Chrome >/dev/null 2>&1; then
    echo "$NAME: Chrome is not installed; add chrome to the profile before this line" >&2
    exit 1
fi

echo "$NAME: opening the Chrome Web Store page; click \"Add to Chrome\""
setsid flatpak run com.google.Chrome "$STORE_URL" >/dev/null 2>&1 &

for _ in $(seq 1 150); do
    if is_installed; then
        echo "$NAME: installed"
        exit 0
    fi
    sleep 2
done

echo "$NAME: not installed after 5 minutes; run ./apply.sh again to retry" >&2
exit 1
