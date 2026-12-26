#!/usr/bin/env bash
# Installs: VectorCraft (vector drawing app by ArtCraft, opens SVG, PDF and AI)
#           and a vectorcraft-cli command for scripts. Alpha: work on copies of
#           important files.
# How:      Flatpak from ArtCraft's own signed repo (ai.storyteller.vectorcraft),
#           system-wide. Exception to the install source order: it isn't on
#           Flathub. Adds the Flathub remote (for the runtime it needs) and the
#           ArtCraft remote first if they're missing.
#           Updates come with `flatpak update`.
# Check:    `flatpak info ai.storyteller.vectorcraft` - if it succeeds,
#           VectorCraft is already installed and nothing is changed. The install
#           is the last step, so a run that failed earlier starts again.
# Sudo:     not needed (flatpak may ask for your password via polkit).
#
# Sandbox:  tightened before the install, for your user only:
#           - no access to Pictures (allowed by default),
#           - no running commands outside the sandbox (VectorCraft has this for
#             its own updater, which `flatpak update` replaces).
#           File > Open and Save can still use any file you pick. The
#           vectorcraft-cli command can't open any of your folders until you
#           allow one.
#
# Manual step
#   Allow the folder scripts should work in (use its full path):
#     flatpak override --user --filesystem="$HOME/path/to/folder" ai.storyteller.vectorcraft
#   See what is allowed:
#     flatpak override --user --show ai.storyteller.vectorcraft
set -euo pipefail

APP_ID="ai.storyteller.vectorcraft"
REMOTE="artcraft-oci"
CLI="$HOME/.local/bin/vectorcraft-cli"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "vectorcraft: already installed"
    exit 0
fi

if [[ -e "$CLI" ]] && ! grep -q "$APP_ID" "$CLI"; then
    echo "vectorcraft: $CLI exists and isn't ours; move it away and run this again" >&2
    exit 1
fi

echo "vectorcraft: tightening the sandbox"
flatpak override --user \
    --nofilesystem=xdg-pictures \
    --no-talk-name=org.freedesktop.Flatpak \
    "$APP_ID"

mkdir -p "$(dirname "$CLI")"
cat >"$CLI" <<WRAPPER
#!/usr/bin/env bash
# Runs the command line that comes inside the VectorCraft Flatpak.
exec flatpak run --command=vectorcraft-cli $APP_ID "\$@"
WRAPPER
chmod +x "$CLI"
echo "vectorcraft: wrote $CLI"

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "vectorcraft: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

if ! flatpak remotes --system --columns=name | grep -qx "$REMOTE"; then
    echo "vectorcraft: adding ArtCraft remote"
    flatpak remote-add --system --if-not-exists "$REMOTE" https://getartcraft.com/artcraft-oci.flatpakrepo
fi

echo "vectorcraft: installing $APP_ID from ArtCraft"
flatpak install --system -y --noninteractive "$REMOTE" "$APP_ID"
echo "vectorcraft: installed"
