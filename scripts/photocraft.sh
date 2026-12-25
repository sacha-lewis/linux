#!/usr/bin/env bash
# Installs: PhotoCraft (layered photo editor by ArtCraft, reads and writes PSD)
#           and a photocraft-cli command for scripts. Early alpha: work on
#           copies of important files.
# How:      Flatpak from ArtCraft's own signed repo (ai.storyteller.photocraft),
#           system-wide. Exception to the install source order: it isn't on
#           Flathub. Adds the Flathub remote (for the runtime it needs) and the
#           ArtCraft remote first if they're missing.
#           Updates come with `flatpak update`.
# Check:    `flatpak info ai.storyteller.photocraft` - if it succeeds,
#           PhotoCraft is already installed and nothing is changed. The install
#           is the last step, so a run that failed earlier starts again.
# Sudo:     not needed (flatpak may ask for your password via polkit).
#
# Sandbox:  tightened before the install, for your user only:
#           - no access to Documents and Pictures (allowed by default),
#           - no running commands outside the sandbox (PhotoCraft has this for
#             its own updater, which `flatpak update` replaces).
#           File > Open and Save can still use any file you pick. The
#           photocraft-cli command can't open any of your folders until you
#           allow one.
#
# Manual step
#   Allow the folder scripts should work in (use its full path):
#     flatpak override --user --filesystem="$HOME/path/to/folder" ai.storyteller.photocraft
#   See what is allowed:
#     flatpak override --user --show ai.storyteller.photocraft
set -euo pipefail

APP_ID="ai.storyteller.photocraft"
REMOTE="artcraft-oci"
CLI="$HOME/.local/bin/photocraft-cli"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "photocraft: already installed"
    exit 0
fi

if [[ -e "$CLI" ]] && ! grep -q "$APP_ID" "$CLI"; then
    echo "photocraft: $CLI exists and isn't ours; move it away and run this again" >&2
    exit 1
fi

echo "photocraft: tightening the sandbox"
flatpak override --user \
    --nofilesystem=xdg-documents \
    --nofilesystem=xdg-pictures \
    --no-talk-name=org.freedesktop.Flatpak \
    "$APP_ID"

mkdir -p "$(dirname "$CLI")"
cat >"$CLI" <<WRAPPER
#!/usr/bin/env bash
# Runs the command line that comes inside the PhotoCraft Flatpak.
exec flatpak run --command=photocraft-cli $APP_ID "\$@"
WRAPPER
chmod +x "$CLI"
echo "photocraft: wrote $CLI"

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "photocraft: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

if ! flatpak remotes --system --columns=name | grep -qx "$REMOTE"; then
    echo "photocraft: adding ArtCraft remote"
    flatpak remote-add --system --if-not-exists "$REMOTE" https://getartcraft.com/artcraft-oci.flatpakrepo
fi

echo "photocraft: installing $APP_ID from ArtCraft"
flatpak install --system -y --noninteractive "$REMOTE" "$APP_ID"
echo "photocraft: installed"
