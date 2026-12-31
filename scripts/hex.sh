#!/usr/bin/env bash
# Installs: Hex (voice dictation: speak, and it types the text)
# How:      Anomaly's own installer (https://anoma.ly/hex/install-linux.sh),
#           stable releases only. It checks the download's checksum and
#           signature, and puts Hex in ~/.local/share/hex with a link at
#           ~/.local/bin/hex. Hex then updates itself.
#           Exception to the install source order: see
#           docs/features/setup-scripts.md.
# Check:    ~/.local/bin/hex exists. If so, nothing is changed.
# Sudo:     not needed.
#
# The installer also makes Hex start at login (~/.config/autostart).
# By hand afterwards: download a speech model with `hex model install`.
set -euo pipefail

HEX_BIN="$HOME/.local/bin/hex"

if [[ -x "$HEX_BIN" ]]; then
    echo "hex: already installed ($("$HEX_BIN" --version 2>/dev/null || echo "version unknown"))"
    exit 0
fi

installer="$(mktemp)"
trap 'rm -f "$installer"' EXIT

echo "hex: downloading Anomaly's installer"
curl -fsSL -o "$installer" https://anoma.ly/hex/install-linux.sh

echo "hex: installing"
HEX_INSTALL_CHANNEL=stable sh "$installer"

if [[ ! -x "$HEX_BIN" ]]; then
    echo "hex: installer finished but $HEX_BIN is missing" >&2
    exit 1
fi
echo "hex: installed; run 'hex model install' to download a speech model, then open Hex"
