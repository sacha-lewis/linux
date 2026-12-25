# Installing PhotoCraft on Linux: notes for discussion

Context for Claude: I'm deciding how to install PhotoCraft on my Linux machine. These notes come from a Claude Code session on 2026-12-25 that read PhotoCraft's docs, package files and Flatpak repo. Nothing has been installed or tested yet. Help me think through the open questions at the end.

## My goal

Control PhotoCraft on my own machine through commands or an API (scripts and AI agents), as well as using it as a normal app.

## My setup

- Aurora DX (Fedora-based, with a read-only system image), x86_64.
- My apps are installed by a public Git repo of bash scripts, one per app. Each script is safe to run twice.
- The repo's install order: what Aurora provides, then Flatpak (Flathub), then Homebrew, then a custom download. It avoids `rpm-ostree` layering.
- One existing exception: Bitwarden is an AppImage because it must not be sandboxed. Its script handles updates.

## What PhotoCraft is

- A free, open-source photo editor by ArtCraft, written in Rust (MIT or Apache-2.0). It reads and writes layered PSD files.
- Early alpha. Latest stable is 0.24.6 (2026-12-10), with six stable releases between Dec 6 and Dec 10.
- Page: https://getartcraft.com/apps/photocraft
- Source: https://github.com/storytold/photocraft

## Ways to control it

- **`photocraft-cli run` / `batch`:** open, edit and save images without the app window. The project says it has 500+ commands.
- **`photocraft-cli mcp`:** an MCP server for AI agents, either without a window or connected to the running app.
- **`photocraft --control <port>`:** a JSON control channel into the running app, on `127.0.0.1` only, protected by a token.

The MCP server and control channel can only read and write inside folders named at launch (`--automation-read-root`, `--automation-write-root`). This applies to every install type.

## Install options

### Flatpak from ArtCraft's own repo (current recommendation)
- Signed, and updates with `flatpak update`. About 210 MB to download, 450 MB installed.
- Includes `photocraft-cli`, and shares the host network, so the control channel should be reachable from my scripts.
- Scripts can only reach files in Documents and Pictures unless I grant more folders.
- Not on Flathub, so I'd be trusting ArtCraft directly.
- By default it may talk to `org.freedesktop.Flatpak`, which lets an app run commands outside the sandbox. Upstream says this is for the in-app updater. The plan is to block it.

### AppImage
- Same app and CLI (`--cli`), no sandbox, so it can reach any file I can.
- Updates need AppImageUpdate or our own script, as with Bitwarden.
- Best if scripts must run on files all over the disk.

### Build from source
- Needs a Rust toolchain in a container, and a rebuild for every release.
- Only worth it if I want to change the code.

### RPM
- Needs `rpm-ostree` layering, which my repo avoids.

## Current plan

1. Add `scripts/photocraft.sh`: install the Flatpak system-wide and block the sandbox escape.
2. Add a small `~/.local/bin/photocraft-cli` wrapper so scripts and MCP clients can call it by name.
3. List it in the profile, off by default because it is alpha.
4. Test the CLI, the control channel, and saving a copy of a PSD.

## Known limits

- Dropping files onto the window doesn't work on Wayland. Use File > Open or paste.
- ArtCraft documents a per-user Flatpak install. The plan uses a system-wide one to match my other apps, so that needs testing.
- Keep GIMP installed, and work on copies of important files.

## Open questions

1. What do I want to automate: batch edits on files, or driving the open app live?
2. Will scripts work in one or two set folders, or anywhere on the disk? Set folders suit the Flatpak; anywhere suits the AppImage.
3. If set folders, is `~/Pictures/photocraft` a good one? It needs no extra permission.
4. Should the sandbox escape be blocked from the start?
5. Should PhotoCraft be off by default for new machines, or on everywhere?
6. Is an early alpha stable enough to build automation on now?

## Decisions

- 2026-12-25: `photocraft` script installs the Flatpak system-wide from ArtCraft's own repo. Exception to the install source order, because PhotoCraft isn't on Flathub; add it to the exceptions table in `docs/features/setup-scripts.md` at closing.
- 2026-12-25: the script removes PhotoCraft's access to Documents and Pictures and blocks running commands outside the sandbox. The folder for scripts is allowed by hand, so its path stays out of this public repo.
- 2026-12-25: a `~/.local/bin/photocraft-cli` wrapper runs the CLI inside the Flatpak.
- 2026-12-25: off by default in `profile.example`, because it is early alpha.
- 2026-12-25: this to-do covers the install only. Controlling the edits gets its own spec.
