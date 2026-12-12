#!/usr/bin/env bash
# Installs: JetBrains Toolbox (manages PhpStorm and other JetBrains IDEs)
# How:      Aurora's own recipe, `ujust install-jetbrains-toolbox` (Homebrew cask
#           jetbrains-toolbox-linux from the ublue-os tap). Aurora maintains it,
#           so we don't copy its steps. It runs without prompts.
#           Runs `brew update` first: on a fresh machine Homebrew can be too
#           old for the recipe, which then fails.
# Check:    `brew list --cask jetbrains-toolbox-linux` - if it succeeds, Toolbox
#           is already installed and nothing is changed.
# Sudo:     not needed.
set -euo pipefail

if brew list --cask jetbrains-toolbox-linux >/dev/null 2>&1; then
    echo "jetbrains-toolbox: already installed"
    exit 0
fi

echo "jetbrains-toolbox: updating Homebrew"
brew update

echo "jetbrains-toolbox: installing with ujust install-jetbrains-toolbox"
ujust install-jetbrains-toolbox
echo "jetbrains-toolbox: installed"
