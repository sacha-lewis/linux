# Hermes: private AI chat

> **Removed 2027-01-02, kept only as history.** `privateai` and `scripts/hermes-agent.sh` no longer exist. Use [DigiAI](digi-ai.md) instead.

Chat with an AI in the laptop's terminal (`privateai`) while the model runs on a Windows gaming PC (RTX 3070) at home. Used mainly for diagnosing problems on Aurora. Cloud assistants stay separate, for planning and discussion.

| Machine | Runs | Set up with |
|---|---|---|
| Linux laptop | Hermes Agent, chat history | `scripts/hermes-agent.sh` |
| Windows PC | Ollama and the model, shared through Tailscale | [scripts/hermes-windows.md](../../scripts/hermes-windows.md) |

Origin: 2026-12-30, asked for a private assistant split over the two machines; agreed to start with the small `qwen3.5:4b` model and chat only.

## How it is set up

Checked on the laptop on 2027-01-01, without changing anything. The PC's name and addresses are left out because this repo is public.

Hermes Agent runs directly on the Linux laptop, as your own user, with no container. It is started by hand with `privateai`. The model runs in Ollama on the Windows PC and is reached over Tailscale. In `privateai`, Hermes can only chat: no shell, files or web. Plain `hermes` skips that limit and could reach everything your user can.

```text
Laptop terminal (privateai)
  -> Hermes Agent (same laptop)
  -> Tailscale
  -> Windows PC: Ollama -> qwen3.5:4b on the RTX 3070
```

| Area | Finding | Proof |
|---|---|---|
| Install | Version 1.1.2 in `~/.hermes-private`; no systemd service | `gateway_state.json`, `systemctl --user list-unit-files` |
| Install | An open chat has a helper process running beside it | `ps` |
| Isolation | On the host as your own user; no container or mounts | `ps`, `podman ps -a`, `docker ps -a` |
| Model | Endpoint is `http://<PC name>:11434/v1`, no fallback provider | `config.yaml`; the PC answered and listed the model |
| Network | Hermes listens on 127.0.0.1 only, on two ports that can change | `ss -tlnp` |
| Network | Its dashboard page loads without a login, but sessions, config and keys are refused (401) | `curl` |
| Network | The laptop shares nothing through Tailscale Serve | `tailscale serve status` |
| Permissions | `privateai` allows only `clarify` (asking you a question) | `--toolsets clarify` in `~/.local/bin/privateai` |
| Permissions | The model tried `terminal` once and `read_file` once; both were refused | `state.db` |
| Permissions | No MCP servers, messaging or scheduled jobs found | `config.yaml`, `gateway_state.json`, `cron/` |
| Permissions | Default approval is `smart`: an AI approves commands it judges low-risk without asking | Hermes' `config_defaults.py` |
| Reach | With all tools on: `~/.ssh`, every project and mounted cloud drives | file permissions |
| Reach | A user in the `docker` group effectively has root, and so would Hermes | `id` |
| Data | Chats are in `state.db`; `memories/` is empty; the laptop's disk is encrypted | `ls`, `lsblk` |
| Data | Metrics are off; web requests other than to the PC go to a dead-end proxy | `config.yaml`, `privateai` |
| Data | No API keys are set | `.env` |

### Unknown

- Whether other Tailscale devices can also reach Ollama, which has no login. To check, run the `curl` test at the end of step 7 in [hermes-windows.md](../../scripts/hermes-windows.md) from another device: it must fail.
- How Ollama is bound on the PC, and whether the model is fully on the graphics card. Neither can be seen from the laptop.
- Whether anything could bypass the proxy (see "Limits" below).

## Install

Set up the PC first. Then, on the laptop, with the PC's Tailscale name:

```bash
HERMES_RIG=<PC name> bash scripts/hermes-agent.sh
```

The name is saved only on the laptop, never in this public repo. `hermes-agent` is off in `profile.example` because it needs the PC. Without `HERMES_RIG`, the script installs Hermes and prints the command above.

## Use

```bash
privateai                    # start a chat
privateai --resume latest    # continue the last one
```

- The first start asks "Help improve Hermes?" (usage metrics). Answer **No**.
- The PC must be awake with Ollama and Tailscale running.
- **It can't run commands or read files.** Run a check yourself and paste only the relevant lines.
- **It may claim otherwise.** Asked to create a file, the model said it had, and it hadn't (seen 2026-12-30). Believe your own output, not its claims about what it did.

A prompt that works well:

> Firefox won't start on Aurora. Review these results. Tell me what they establish, what remains uncertain and the next single read-only check you would run. Wait for my result.

To ask a cloud assistant for help, have `privateai` write a short summary without names, paths, passwords or client data. Read it yourself before copying it over.

## Rules and decisions

- **One folder:** Hermes and its data are both in `~/.hermes-private`. Installed in one folder with its data in another, it refuses to start.
- **Use `privateai`, not `hermes`.** Plain `hermes` skips the protections below.
- **Only the PC:** the provider is the PC, with no fallback. `privateai` starts with a clean environment, so API keys in the shell don't reach it. Hermes' borrowing of Claude Code and Codex logins, and its usage metrics, are turned off.
- **No other web requests:** by default Hermes downloads model and plugin lists while you chat. `privateai` sends all web requests except those to the PC to a dead end.
- **A helper process** starts with a chat and stops by itself after 10 idle minutes. It is not a login service.

**Limits:** this is configured to be private, not guaranteed. The dead end works through proxy settings, which a program can ignore; only a firewall would enforce it. Chat history stays unencrypted in `~/.hermes-private`, so it is also in any backup of the home folder.

## Update and remove

```bash
HERMES_HOME=~/.hermes-private hermes update
```

To remove it, chat history included, delete `~/.hermes-private` and `privateai`, `hermes`, `hermes-acp` and `hermes-agent` in `~/.local/bin`.

## Not done yet

- Letting Hermes run checks itself. Its default approval mode (`smart`) lets an AI approve commands it judges low-risk; asking before every command must be tested first.
- A firewall that allows Hermes to reach only the PC.
- Running Hermes in rootless Podman. Worth doing when it gets real tools; while `privateai` can only chat, it adds little. The smallest change:
  - Build a small image with Hermes in it, and have `privateai` start it with `podman run --rm -it`.
  - Mount one project folder, plus a separate volume for Hermes' own data. Never mount the home folder, `~/.ssh` or the Docker socket.
  - Test that the container can still reach the PC over Tailscale.

## Testing

### Install

**Intent:** Hermes installs unattended, and `privateai` never exists with cloud settings.

**Surfaces:**
- `scripts/hermes-agent.sh`

#### Scenarios

- [x] On a fresh home folder it installs without sudo or questions (checked 2026-12-30, version 1.1.2).
- [x] Without `HERMES_RIG`, it doesn't create `privateai` and prints the command to run.
- [x] A second run changes nothing and reports "already installed".
- [x] A `HERMES_RIG` with `http://` or a port is refused.
- [ ] A different `HERMES_RIG` switches to the new PC.

### Privacy

**Intent:** Chats go to the PC and nowhere else.

**Surfaces:**
- `~/.local/bin/privateai`

#### Scenarios

- [x] The model on the PC answers a single question (`privateai -Q -q "..."`).
- [ ] A normal back-and-forth chat works after the first-start question.
- [x] During a chat, the only other machine contacted is the PC (checked 2026-12-30 by sampling open connections).
- [x] Asked to use a terminal, it can't: no file is created.
- [x] With the PC unreachable, `privateai` says so and exits.
- [ ] With Ollama quit on the PC, `privateai` says so and no answer comes from elsewhere.
