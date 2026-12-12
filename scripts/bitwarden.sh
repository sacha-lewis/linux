#!/usr/bin/env bash
# Installs: Bitwarden desktop, and keeps it updated.
# How:      AppImage from Bitwarden's own update feed
#           (https://artifacts.bitwarden.com/desktop/latest-linux.yml), saved as
#           ~/Applications/Bitwarden.AppImage, with its SHA-512 checked before
#           use. Adds a menu entry (~/.local/share/applications/bitwarden.desktop).
#           Exception to the install source order: not Flatpak, because
#           Bitwarden must not be sandboxed (it talks to other apps, e.g. as
#           the SSH agent).
# Check:    The AppImage exists and ~/Applications/.Bitwarden.AppImage.version
#           matches the feed's latest version. If so, nothing is changed.
#           If a newer version is out, it is downloaded and replaces the old
#           one (restart Bitwarden to use it). If the feed can't be reached,
#           an existing install is left as it is.
# Sudo:     not needed.
set -euo pipefail

FEED="https://artifacts.bitwarden.com/desktop"
APP_DIR="$HOME/Applications"
APPIMAGE="$APP_DIR/Bitwarden.AppImage"
VERSION_FILE="$APP_DIR/.Bitwarden.AppImage.version"
DESKTOP_FILE="$HOME/.local/share/applications/bitwarden.desktop"
ICON_FILE="$HOME/.local/share/icons/bitwarden.png"

add_menu_entry() {
    [[ -f "$DESKTOP_FILE" ]] && return 0
    echo "bitwarden: adding menu entry"
    local tmp target
    tmp="$(mktemp -d)"
    (
        cd "$tmp"
        "$APPIMAGE" --appimage-extract bitwarden.png >/dev/null
        target="$(readlink squashfs-root/bitwarden.png || true)"
        [[ -n "$target" ]] && "$APPIMAGE" --appimage-extract "$target" >/dev/null
        mkdir -p "$(dirname "$ICON_FILE")"
        cp -L squashfs-root/bitwarden.png "$ICON_FILE"
    ) || echo "bitwarden: could not extract the icon; menu entry will have none" >&2
    rm -rf "$tmp"
    mkdir -p "$(dirname "$DESKTOP_FILE")"
    cat > "$DESKTOP_FILE" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Bitwarden
Comment=Password manager
Exec=$APPIMAGE %U
Icon=$ICON_FILE
Terminal=false
Categories=Utility;Security;
StartupWMClass=Bitwarden
MimeType=x-scheme-handler/bitwarden;
DESKTOP
}

if ! feed="$(curl -fsSL "$FEED/latest-linux.yml")"; then
    if [[ -x "$APPIMAGE" ]]; then
        echo "bitwarden: already installed (could not reach the update feed to check for updates)"
        exit 0
    fi
    echo "bitwarden: could not reach $FEED" >&2
    exit 1
fi

latest="$(awk '/^version:/ {print $2; exit}' <<<"$feed")"
file="$(awk '$1 == "-" && $2 == "url:" && $3 ~ /x86_64\.AppImage$/ {print $3; exit}' <<<"$feed")"
sha512="$(awk -v f="$file" '$3 == f {getline; print $2; exit}' <<<"$feed")"
if [[ -z "$latest" || -z "$file" || -z "$sha512" ]]; then
    echo "bitwarden: could not read the AppImage version from the update feed" >&2
    exit 1
fi

installed="$(cat "$VERSION_FILE" 2>/dev/null || echo unknown)"
if [[ -x "$APPIMAGE" && "$installed" == "$latest" ]]; then
    add_menu_entry
    echo "bitwarden: already installed ($installed, up to date)"
    exit 0
fi

if [[ -x "$APPIMAGE" ]]; then
    echo "bitwarden: updating from $installed to $latest"
else
    echo "bitwarden: installing $latest"
fi

mkdir -p "$APP_DIR"
download="$APP_DIR/.Bitwarden.AppImage.download"
trap 'rm -f "$download"' EXIT
curl -fL --progress-bar -o "$download" "$FEED/$file"

actual="$(openssl dgst -sha512 -binary "$download" | base64 -w0)"
if [[ "$actual" != "$sha512" ]]; then
    echo "bitwarden: checksum mismatch for $file; nothing changed" >&2
    exit 1
fi

chmod +x "$download"
mv -f "$download" "$APPIMAGE"
echo "$latest" > "$VERSION_FILE"
add_menu_entry

echo "bitwarden: $latest ready at $APPIMAGE"
if pgrep -f "Bitwarden.AppImage" >/dev/null; then
    echo "bitwarden: Bitwarden is running the old version; quit and reopen it to update"
fi
