#!/usr/bin/env bash
# Activates: Tailscale (private network to company machines)
# How:      Tailscale is already in the Aurora image, so nothing is installed.
#           This turns on the tailscaled service and logs this machine in.
#           Aurora's `ujust toggle-tailscale` is not used because it asks
#           Enable/Disable in a menu; this runs the same systemctl command.
#           Login: `tailscale up` prints a link; open it and sign in. The
#           script waits until you have.
# Check:    tailscaled is enabled and running, and `tailscale status` shows
#           this machine logged in (BackendState "Running"). If so, nothing
#           is changed.
# Sudo:     yes, to enable the service and to log in (tailscale up).
set -euo pipefail

backend_state() {
    tailscale status --json 2>/dev/null | grep -m1 -o '"BackendState": *"[^"]*"' | cut -d'"' -f4
}

if ! command -v tailscale >/dev/null 2>&1; then
    echo "tailscale: not found; it should be part of the Aurora image" >&2
    exit 1
fi

if systemctl is-enabled --quiet tailscaled && systemctl is-active --quiet tailscaled \
    && [[ "$(backend_state)" == "Running" ]]; then
    echo "tailscale-activate: already installed (activated: running and logged in)"
    exit 0
fi

if ! systemctl is-enabled --quiet tailscaled || ! systemctl is-active --quiet tailscaled; then
    echo "tailscale-activate: enabling the tailscaled service (needs sudo)"
    sudo systemctl enable --now tailscaled
fi

if [[ "$(backend_state)" != "Running" ]]; then
    echo "tailscale-activate: logging in; open the link below and sign in (needs sudo)"
    sudo tailscale up
fi

echo "tailscale-activate: running and logged in"
