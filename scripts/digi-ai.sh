#!/usr/bin/env bash
# Installs: DigiAI (command `digi-ai`): Hermes Agent in a locked-down container,
#           using a model on your own Windows PC over Tailscale.
#           Set up the PC first: scripts/digi-ai-server-windows.md
# How:      Hermes' own image from Docker Hub, run with rootless Podman (in
#           Aurora). About 3.8 GB. The image is fixed to one exact version, set
#           in scripts/digi-ai/digi-ai.
# Usage:    DIGI_AI_PC=<PC's Tailscale name> bash scripts/digi-ai.sh
#           Needed the first time, and again if the PC's name changes. It is
#           saved in ~/.config/digi-ai/model-host, never in this public repo.
# Check:    the image is there, and the installed files match this repo. Files
#           that differ are replaced, so make changes here, not in ~/.config.
#           Only whitelist.conf is yours to edit there; it is never replaced.
# Sudo:     not needed.
#
# More: docs/features/digi-ai.md
set -euo pipefail

SOURCE="$(cd "$(dirname "$0")" && pwd)/digi-ai"
CONF="$HOME/.config/digi-ai"
BIN="$HOME/.local/bin/digi-ai"
WORKSPACE="$HOME/digi-workspace"
IMAGE="$(sed -n 's/^IMAGE="\(.*\)"$/\1/p' "$SOURCE/digi-ai")"
PC="${DIGI_AI_PC:-}"
changed=false

if [[ -n "$PC" && ! "$PC" =~ ^[A-Za-z0-9.-]+$ ]]; then
    echo "digi-ai: DIGI_AI_PC must be only a name or IPv4 address, without http:// or a port" >&2
    exit 1
fi
if [[ -L "$WORKSPACE" ]]; then
    echo "digi-ai: $WORKSPACE is a link; it must be a real folder" >&2
    exit 1
fi

mkdir -p "$WORKSPACE" "$CONF" "$(dirname "$BIN")"
chmod 700 "$CONF" "$WORKSPACE"

place() {   # place <source file> <destination> <mode>
    cmp -s "$1" "$2" && return
    install -m "$3" "$1" "$2"
    echo "digi-ai: placed $2"
    changed=true
}
for file in SOUL.md config.yaml forward.py helper.py bridge.py export.py; do
    place "$SOURCE/$file" "$CONF/$file" 644
done

if [[ ! -e "$CONF/whitelist.conf" ]]; then     # yours to edit, so never replaced
    place "$SOURCE/whitelist.conf" "$CONF/whitelist.conf" 644
fi

if [[ -n "$PC" && "$(cat "$CONF/model-host" 2>/dev/null)" != "$PC" ]]; then
    echo "$PC" > "$CONF/model-host"
    echo "digi-ai: saved the PC's name"
    changed=true
fi

if ! podman image exists "$IMAGE"; then
    echo "digi-ai: downloading Hermes (about 1.3 GB)"
    podman pull -q "$IMAGE" >/dev/null
    changed=true
fi

place "$SOURCE/digi-ai" "$BIN" 755

if [[ ! -s "$CONF/model-host" ]]; then
    echo "digi-ai: installed, but it doesn't know your PC yet. Run:"
    echo "  DIGI_AI_PC=<PC's Tailscale name> bash scripts/digi-ai.sh"
elif $changed; then
    echo "digi-ai: installed; run: cd ~/digi-workspace && digi-ai"
else
    echo "digi-ai: already installed"
fi
