#!/usr/bin/env bash
# Installs: FilmCraft (video editor by ArtCraft, in the style of Premiere Pro)
#           and a filmcraft-cli command for scripts. Alpha: work on copies of
#           important files.
# How:      Flatpak from ArtCraft's own signed repo (ai.storyteller.filmcraft),
#           system-wide. Exception to the install source order: it isn't on
#           Flathub. Adds the Flathub remote (for the runtime it needs) and the
#           ArtCraft remote first if they're missing.
#           Updates come with `flatpak update`.
# Check:    `flatpak info ai.storyteller.filmcraft` - if it succeeds,
#           FilmCraft is already installed and nothing is changed. The install
#           is the last step, so a run that failed earlier starts again.
# Sudo:     not needed (flatpak may ask for your password via polkit).
#
# Sandbox:  tightened before the install, for your user only:
#           - your Videos folder only, instead of the whole home folder and
#             all external drives (allowed by default),
#           - no running commands outside the sandbox (FilmCraft has this for
#             its own updater, which `flatpak update` replaces).
#           A project finds its footage by full path, so footage outside
#           Videos shows as offline until you allow its folder.
#
# Manual step
#   Allow another footage folder or drive (use its full path):
#     flatpak override --user --filesystem="/run/media/$USER/drive-name" ai.storyteller.filmcraft
#   See what is allowed:
#     flatpak override --user --show ai.storyteller.filmcraft
set -euo pipefail

APP_ID="ai.storyteller.filmcraft"
REMOTE="artcraft-oci"
CLI="$HOME/.local/bin/filmcraft-cli"

if flatpak info "$APP_ID" >/dev/null 2>&1; then
    echo "filmcraft: already installed"
    exit 0
fi

if [[ -e "$CLI" ]] && ! grep -q "$APP_ID" "$CLI"; then
    echo "filmcraft: $CLI exists and isn't ours; move it away and run this again" >&2
    exit 1
fi

echo "filmcraft: tightening the sandbox"
flatpak override --user \
    --nofilesystem=home \
    --nofilesystem=/media \
    --nofilesystem=/run/media \
    --nofilesystem=/mnt \
    --filesystem=xdg-videos \
    --no-talk-name=org.freedesktop.Flatpak \
    "$APP_ID"

mkdir -p "$(dirname "$CLI")"
cat >"$CLI" <<WRAPPER
#!/usr/bin/env bash
# Runs the command line that comes inside the FilmCraft Flatpak.
exec flatpak run --command=filmcraft-cli $APP_ID "\$@"
WRAPPER
chmod +x "$CLI"
echo "filmcraft: wrote $CLI"

if ! flatpak remotes --columns=name | grep -qx flathub; then
    echo "filmcraft: adding Flathub remote"
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
fi

if ! flatpak remotes --system --columns=name | grep -qx "$REMOTE"; then
    echo "filmcraft: adding ArtCraft remote"
    flatpak remote-add --system --if-not-exists "$REMOTE" https://getartcraft.com/artcraft-oci.flatpakrepo
fi

echo "filmcraft: installing $APP_ID from ArtCraft"
flatpak install --system -y --noninteractive "$REMOTE" "$APP_ID"
echo "filmcraft: installed"
