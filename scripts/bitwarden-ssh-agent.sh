#!/usr/bin/env bash
# Sets up: Bitwarden as the SSH agent, so ssh, git and PhpStorm use the SSH
#           keys stored in Bitwarden (Bitwarden asks you to approve each use).
# How:      Points SSH_AUTH_SOCK at Bitwarden's socket,
#           ~/.bitwarden-ssh-agent.sock, instead of the system's empty
#           ssh-agent (/run/user/<uid>/ssh-agent.socket). Two files:
#           - ~/.config/environment.d/bitwarden-ssh-agent.conf for the desktop
#             session, so apps started from the menu (PhpStorm) get it. Plasma
#             only sets its own agent when SSH_AUTH_SOCK is empty.
#           - ~/.bashrc.d/bitwarden-ssh-agent.sh for terminals (Fedora's
#             ~/.bashrc loads everything in ~/.bashrc.d).
#           Takes effect after you log out and back in.
#           Needs, by hand, in Bitwarden: Settings -> "Enable SSH agent", and
#           the keys saved as SSH key items. The script warns if Bitwarden's
#           socket isn't there yet.
# Check:    both files exist with the expected content. If so, nothing is
#           changed.
# Sudo:     not needed.
set -euo pipefail

SOCK="$HOME/.bitwarden-ssh-agent.sock"
ENV_FILE="$HOME/.config/environment.d/bitwarden-ssh-agent.conf"
BASHRC_FILE="$HOME/.bashrc.d/bitwarden-ssh-agent.sh"

ENV_CONTENT='SSH_AUTH_SOCK=${HOME}/.bitwarden-ssh-agent.sock'
BASHRC_CONTENT='export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"'

warn_if_no_socket() {
    if [[ ! -S "$SOCK" ]]; then
        echo "bitwarden-ssh-agent: note: $SOCK not found; start Bitwarden and turn on Settings -> Enable SSH agent" >&2
    fi
}

changed=0

# Writes $2 to file $1 unless it already holds exactly that; sets changed=1 if written.
write_if_different() {
    local file="$1" content="$2"
    if [[ -f "$file" && "$(cat "$file")" == "$content" ]]; then
        return 0
    fi
    mkdir -p "$(dirname "$file")"
    printf '%s\n' "$content" >"$file"
    echo "bitwarden-ssh-agent: wrote $file"
    changed=1
}

write_if_different "$ENV_FILE" "$ENV_CONTENT"
write_if_different "$BASHRC_FILE" "$BASHRC_CONTENT"

warn_if_no_socket

if [[ $changed -eq 0 ]]; then
    echo "bitwarden-ssh-agent: already installed"
else
    echo "bitwarden-ssh-agent: done; log out and back in, then 'ssh-add -l' should list your Bitwarden keys"
fi
