#!/usr/bin/env bash
# Sets up: Google Drive as a normal folder, ~/GoogleDrive (files are fetched
#           when opened, and changes are uploaded in the background).
# How:      rclone, which is already in the Aurora image (Homebrew if it isn't),
#           with a remote called "gdrive" and a systemd user service,
#           rclone-gdrive.service, that mounts it each time you log in.
#           On a new machine it asks for your Google OAuth Client ID and Client
#           Secret: copy them from Bitwarden. They are saved only in
#           ~/.config/rclone/rclone.conf, never in this repo. Then a browser
#           opens to sign in to Google; that sign-in is separate per machine.
#           Creating the Client ID the first time: see old/rclone.md.
# Check:    the gdrive remote is signed in, and the service is enabled and
#           running. If so, nothing is changed.
# Sudo:     not needed.
#
# Manual steps
#
# Once, on a computer where Google Drive already works (save the key):
#   1. In a terminal, show the Client ID and Client Secret:
#        grep -E '^client_(id|secret)' ~/.config/rclone/rclone.conf
#   2. Save both in Bitwarden. Leave out the "token" line: each computer gets
#      its own when you sign in.
#   3. In Google Cloud Console -> Google Auth Platform -> Audience, check the
#      publishing status. If it's "Testing" with an External audience, Google
#      ends each sign-in after 7 days; switch it to "In production".
#
# On each new computer:
#   1. Turn on google-drive in your profile and run ./apply.sh in a terminal.
#   2. Paste the Client ID and Client Secret from Bitwarden when asked (the
#      secret stays hidden as you paste).
#   3. Sign in to Google when the browser opens, and allow access.
#   4. After the next restart, log in and check that it started by itself:
#        systemctl --user status rclone-gdrive.service
#      Look for "enabled" and "active (running)".
#
# If Google signs you out later:
#   rclone config reconnect gdrive:
#   systemctl --user restart rclone-gdrive.service
set -euo pipefail

REMOTE="gdrive"
MOUNT_DIR="$HOME/GoogleDrive"
SERVICE="rclone-gdrive.service"
UNIT_FILE="$HOME/.config/systemd/user/$SERVICE"

# True if the remote has a non-empty value for setting $1. Never prints it.
remote_has() {
    rclone config show "$REMOTE" 2>/dev/null | grep -qE "^$1 *= *[^ ]"
}

service_ok() {
    systemctl --user is-enabled --quiet "$SERVICE" && systemctl --user is-active --quiet "$SERVICE"
}

if command -v rclone >/dev/null 2>&1 && remote_has token && service_ok; then
    echo "google-drive: already installed (mounted at $MOUNT_DIR)"
    exit 0
fi

if ! command -v rclone >/dev/null 2>&1; then
    echo "google-drive: installing rclone with Homebrew"
    brew install rclone
fi

if ! remote_has client_id || ! remote_has client_secret; then
    if [[ ! -t 0 ]]; then
        echo "google-drive: run this in a terminal; it needs to ask for the Google Client ID and Secret" >&2
        exit 1
    fi
    echo "google-drive: copy the Google OAuth Client ID and Client Secret from Bitwarden"
    read -rp "Client ID: " client_id
    read -rsp "Client Secret (hidden): " client_secret
    echo
    if [[ -z "$client_id" || -z "$client_secret" ]]; then
        echo "google-drive: both the Client ID and the Client Secret are needed" >&2
        exit 1
    fi
    # Written straight to the file: as rclone arguments, the secret would show
    # in the process list.
    if rclone listremotes | grep -qx "$REMOTE:"; then
        rclone config delete "$REMOTE"
    fi
    conf="$(rclone config file | tail -n 1)"
    mkdir -p "$(dirname "$conf")"
    touch "$conf"
    chmod 600 "$conf"
    printf '\n[%s]\ntype = drive\nclient_id = %s\nclient_secret = %s\nscope = drive\n' \
        "$REMOTE" "$client_id" "$client_secret" >>"$conf"
fi

if ! remote_has token; then
    echo "google-drive: opening your browser; sign in to Google and allow access"
    rclone config reconnect "$REMOTE:" --auto-confirm
fi

if ! rclone lsd "$REMOTE:" >/dev/null; then
    echo "google-drive: can't read Google Drive. To sign in again: rclone config reconnect $REMOTE:" >&2
    echo "google-drive: if the Client ID or Secret was wrong: rclone config delete $REMOTE, then run this again" >&2
    exit 1
fi

if [[ ! -f "$UNIT_FILE" ]]; then
    mkdir -p "$(dirname "$UNIT_FILE")"
    # %h is systemd's name for your home folder.
    cat >"$UNIT_FILE" <<UNIT
[Unit]
Description=Google Drive rclone mount

[Service]
Type=notify
ExecStartPre=/usr/bin/mkdir -p %h/GoogleDrive
ExecStart=$(command -v rclone) mount $REMOTE: %h/GoogleDrive \\
    --vfs-cache-mode=full \\
    --vfs-cache-max-size=20G \\
    --vfs-cache-max-age=24h
ExecStop=/usr/bin/fusermount3 -u %h/GoogleDrive
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
UNIT
    echo "google-drive: wrote $UNIT_FILE"
fi

systemctl --user daemon-reload
systemctl --user enable --now "$SERVICE"
echo "google-drive: mounted at $MOUNT_DIR"
