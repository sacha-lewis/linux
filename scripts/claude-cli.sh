#!/usr/bin/env bash
# Installs: Claude Code (Anthropic's command-line coding assistant, `claude`)
# How:      Anthropic's native installer (https://claude.ai/install.sh), which
#           puts it in ~/.local/bin/claude. Claude Code then updates itself.
#           Exception to the install source order (not the Homebrew cask):
#           see docs/features/setup-scripts.md.
# Check:    ~/.local/bin/claude exists. If so, nothing is changed.
# Sudo:     not needed.
set -euo pipefail

CLAUDE_BIN="$HOME/.local/bin/claude"

if [[ -x "$CLAUDE_BIN" ]]; then
    echo "claude-cli: already installed ($("$CLAUDE_BIN" --version 2>/dev/null || echo "version unknown"))"
    exit 0
fi

installer="$(mktemp)"
trap 'rm -f "$installer"' EXIT

echo "claude-cli: downloading Anthropic's installer"
curl -fsSL -o "$installer" https://claude.ai/install.sh

echo "claude-cli: installing"
bash "$installer"

if [[ ! -x "$CLAUDE_BIN" ]]; then
    echo "claude-cli: installer finished but $CLAUDE_BIN is missing" >&2
    exit 1
fi
echo "claude-cli: installed; run 'claude' and sign in"
