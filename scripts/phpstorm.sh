#!/usr/bin/env bash
# Installs: PhpStorm
# How:      Through JetBrains Toolbox. The script opens Toolbox; you click
#           "Install" next to PhpStorm. It waits up to 10 minutes.
#           On each new machine this needs one click and a sign-in to your
#           JetBrains licence (at first start of PhpStorm or in Toolbox).
# Check:    ~/.local/share/JetBrains/Toolbox/apps/phpstorm/bin/phpstorm exists.
# Needs:    jetbrains-toolbox (put it before this line in the profile).
# Sudo:     not needed.
set -euo pipefail

PHPSTORM_BIN="$HOME/.local/share/JetBrains/Toolbox/apps/phpstorm/bin/phpstorm"

if [[ -x "$PHPSTORM_BIN" ]]; then
    echo "phpstorm: already installed"
    exit 0
fi

TOOLBOX_BIN="$(brew --prefix 2>/dev/null)/bin/jetbrains-toolbox"
if [[ ! -x "$TOOLBOX_BIN" ]]; then
    echo "phpstorm: JetBrains Toolbox is not installed; add jetbrains-toolbox to the profile before this line" >&2
    exit 1
fi

echo "phpstorm: opening JetBrains Toolbox; click \"Install\" next to PhpStorm"
setsid "$TOOLBOX_BIN" >/dev/null 2>&1 &

for _ in $(seq 1 300); do
    if [[ -x "$PHPSTORM_BIN" ]]; then
        echo "phpstorm: installed"
        exit 0
    fi
    sleep 2
done

echo "phpstorm: not installed after 10 minutes; run ./apply.sh again to retry" >&2
exit 1
