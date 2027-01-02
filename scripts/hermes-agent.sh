#!/usr/bin/env bash
# Installs: Hermes Agent (AI chat in the terminal, command `privateai`), using
#           a model that runs on your own Windows PC over Tailscale.
#           Set up the PC first: scripts/hermes-windows.md
# How:      Nous Research's own installer (https://hermesagent.com/install.sh),
#           without its browser, computer control and background service.
#           Everything goes in ~/.hermes-private (about 3 GB).
#           Exception to the install source order: see
#           docs/features/setup-scripts.md.
# Usage:    HERMES_RIG=<PC's Tailscale name or address> bash scripts/hermes-agent.sh
#           Needed the first time, and again if the PC's name changes. It is
#           saved in ~/.hermes-private/config.yaml, never in this public repo.
#           Without it, Hermes is installed but `privateai` is not set up.
# Check:    Hermes is installed and ~/.local/bin/privateai exists. If so,
#           nothing is changed, unless HERMES_RIG names a different PC.
# Sudo:     not needed.
#
# The installer adds ~/.local/bin to PATH in your shell's startup files if it
# is not there yet.
#
# HOW IT WORKS (checked on a working laptop 2027-01-01, Hermes 1.1.2)
#
#   You, in a terminal on the laptop
#     |  privateai
#     v
#   Hermes Agent (laptop: the chat program and its history)
#     |  http://<PC>:11434/v1, encrypted on the way by Tailscale
#     v
#   Tailscale Serve on the PC -> Ollama (listens on the PC only)
#     v
#   qwen3.5:4b on the PC's graphics card
#
# Start:     by hand, with `privateai`. No login service. Each chat also starts
#            a helper process, which stops by itself once idle.
# Isolation: none. Hermes runs directly on the laptop as your own user, not in
#            a container. What holds it back is the tool limit below.
# Model:     thinking happens on the PC, so it must be awake. There is no
#            fallback to a cloud model.
# Network:   Hermes listens on 127.0.0.1 only (its helper and a dashboard), so
#            other machines can't connect to it. It only connects out, to the PC.
#            Ollama has no login: the Tailscale rules decide who can use it.
# Tools:     `privateai` allows one, `clarify` (ask you a question). No shell,
#            files, web, MCP or messaging. The limit is the `--toolsets clarify`
#            in ~/.local/bin/privateai, NOT in config.yaml.
#            Plain `hermes` has no such limit: it gets the full default tools,
#            including shell and files. Its default approval mode ("smart")
#            lets an AI approve commands it judges low-risk without asking you.
# Reach:     with all tools on, it could read and write whatever you can:
#            ~/.ssh, every project, mounted cloud drives. If your user is in
#            the docker group, that amounts to root on the laptop.
# Data:      all in ~/.hermes-private: chats in state.db, settings in
#            config.yaml, plus memories/, skills/ and logs/. What you type goes
#            to the PC and, by design, nowhere else.
#
# Set up the PC: scripts/hermes-windows.md
# Daily use, decisions, limits and tests: docs/features/hermes.md
set -euo pipefail

HERMES_DIR="$HOME/.hermes-private"
HERMES_BIN="$HOME/.local/bin/hermes"
PRIVATEAI_BIN="$HOME/.local/bin/privateai"
MODEL="qwen3.5:4b"
CONTEXT="65536"
RIG="${HERMES_RIG:-}"

if [[ -n "$RIG" && ! "$RIG" =~ ^[A-Za-z0-9.-]+$ ]]; then
    echo "hermes-agent: HERMES_RIG must be only a name or IPv4 address, without http:// or a port" >&2
    exit 1
fi
BASE_URL="http://$RIG:11434/v1"

ours() { [[ -x "$HERMES_BIN" ]] && grep -qF "$HERMES_DIR/" "$HERMES_BIN"; }
points_at_rig() { grep -qF "$BASE_URL" "$HERMES_DIR/config.yaml" 2>/dev/null; }

if ours && [[ -x "$PRIVATEAI_BIN" ]] && { [[ -z "$RIG" ]] || points_at_rig; }; then
    echo "hermes-agent: already installed"
    exit 0
fi

if [[ -e "$HERMES_BIN" ]] && ! ours; then
    echo "hermes-agent: $HERMES_BIN belongs to another Hermes install; nothing was changed" >&2
    exit 1
fi

if ! ours; then
    installer="$(mktemp)"
    trap 'rm -f "$installer"' EXIT
    echo "hermes-agent: downloading the installer"
    curl -fsSL -o "$installer" https://hermesagent.com/install.sh
    echo "hermes-agent: installing (takes a few minutes)"
    bash "$installer" --hermes-home "$HERMES_DIR" --non-interactive \
        --no-gateway-service --skip-browser --skip-computer-use </dev/null
    if ! ours; then
        echo "hermes-agent: installer finished but $HERMES_BIN is missing" >&2
        exit 1
    fi
fi
chmod 700 "$HERMES_DIR"

if [[ -z "$RIG" ]]; then
    echo "hermes-agent: installed, but not connected to a PC yet. Run:"
    echo "  HERMES_RIG=<PC's Tailscale name> bash scripts/hermes-agent.sh"
    exit 0
fi

echo "hermes-agent: connecting to the model on the PC"
setting() { HERMES_HOME="$HERMES_DIR" "$HERMES_BIN" config set "$1" "$2" >/dev/null; }
setting model.provider custom
setting model.default "$MODEL"
setting model.base_url "$BASE_URL"
setting model.context_length "$CONTEXT"
setting fallback_providers '[]'         # never fall back to another provider
setting updates.check false             # no update check at every start
setting model_catalog.enabled false     # no online list of cloud models
setting auth.adopt_external_logins false        # leave Claude Code and Codex logins alone
setting telemetry.shared_metrics.enabled false  # no usage metrics; Hermes still
setting telemetry.shared_metrics.send false     # asks once, at the first start

# Written last, so `privateai` never exists with the installer's default
# (cloud) settings. env -i keeps API keys in your shell away from Hermes.
# Hermes fetches model and plugin lists from the internet while you chat; the
# proxy lines send every web request except those to the PC to a dead end.
cat > "$PRIVATEAI_BIN" <<LAUNCHER
#!/usr/bin/env bash
# Private AI chat (made by scripts/hermes-agent.sh). Chat only: no terminal or files.
RIG="$RIG"
LAUNCHER
cat >> "$PRIVATEAI_BIN" <<'LAUNCHER'
if ! curl --noproxy '*' -fsS --max-time 10 -o /dev/null "http://$RIG:11434/v1/models" 2>/dev/null; then
    echo "privateai: can't reach the model on $RIG. Is the PC awake, with Ollama and Tailscale running?" >&2
    exit 1
fi
exec env -i HOME="$HOME" USER="${USER:-}" TERM="${TERM:-dumb}" LANG="${LANG:-C.UTF-8}" \
    PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin" \
    HERMES_HOME="$HOME/.hermes-private" \
    http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 all_proxy=http://127.0.0.1:9 \
    HTTP_PROXY=http://127.0.0.1:9 HTTPS_PROXY=http://127.0.0.1:9 ALL_PROXY=http://127.0.0.1:9 \
    no_proxy="localhost,127.0.0.1,::1,$RIG" NO_PROXY="localhost,127.0.0.1,::1,$RIG" \
    hermes chat --toolsets clarify "$@"
LAUNCHER
chmod 755 "$PRIVATEAI_BIN"

if curl --noproxy '*' -fsS --max-time 10 "$BASE_URL/models" 2>/dev/null | grep -qF "\"$MODEL\""; then
    echo "hermes-agent: installed; run 'privateai' and answer No to 'Help improve Hermes?'"
else
    echo "hermes-agent: installed, but $MODEL on the PC can't be reached right now."
    echo "  Check that the PC is awake with Ollama running, then run 'privateai'."
fi
