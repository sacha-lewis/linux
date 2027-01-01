#!/usr/bin/env bash
# Installs: audible-cli, which lists and downloads the audiobooks in your own
#           Audible library (command `audible`).
# How:      `uv tool install` from PyPI, the install its author recommends; uv
#           itself comes from Homebrew. Exception to the install source order:
#           see docs/features/setup-scripts.md.
#           Uses its own Python 3.14, downloaded by uv if needed, because
#           audible-cli doesn't support Aurora's Python 3.15.
#           Runs `brew update` first if uv is missing: on a fresh machine
#           Homebrew can be too old to install from.
# Check:    ~/.local/bin/audible runs. If so, nothing is changed.
# Update:   uv tool upgrade audible-cli
# Sudo:     not needed.
#
# First use: `audible quickstart` signs in to Amazon. It saves the login in
# ~/.audible; never commit or share that folder.
set -euo pipefail

AUDIBLE_BIN="$HOME/.local/bin/audible"

if version="$("$AUDIBLE_BIN" --version 2>/dev/null)"; then
    echo "audible-cli: already installed ($version)"
    exit 0
fi

if ! command -v uv >/dev/null; then
    echo "audible-cli: updating Homebrew"
    brew update
    echo "audible-cli: installing uv with Homebrew"
    brew install uv
fi

echo "audible-cli: installing"
# --force: also repairs an install that is there but doesn't run.
UV_TOOL_BIN_DIR="$HOME/.local/bin" uv tool install --force --python 3.14 "audible-cli[cryptography]"

if ! "$AUDIBLE_BIN" --version >/dev/null; then
    echo "audible-cli: installed, but $AUDIBLE_BIN doesn't run" >&2
    exit 1
fi
echo "audible-cli: installed; run 'audible quickstart' to sign in"
