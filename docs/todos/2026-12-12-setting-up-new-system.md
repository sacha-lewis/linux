# Feature: Profile-driven setup scripts

## Context

This is a **public** GitHub repo that sets up an Aurora DX (Fedora Silverblue-based) Linux machine from a clean install.

The goal is to rebuild any machine by:

1. cloning this repo,
2. copying `profile.example` to `profile`,
3. uncommenting the apps this machine should get,
4. running `./apply.sh`.

The scripts do the work. AI helps write and fix them, but they must run without AI.

We are rebuilding the repo **one app at a time**. Don't write scripts for apps that haven't been asked for yet.

## Rules

- **Public repo.** No secrets, tokens, passwords, client names, server addresses or personal emails in any committed file.
- **Safe to run twice.** Every script checks whether its app is already installed. If it is, it prints that and exits 0 without changing anything.
- **One script per app.** The file is `scripts/<name>.sh`, and `<name>` is exactly what appears in the profile.
- **Respect the immutable OS.** Don't use `rpm-ostree` layering unless the task explicitly asks for it. Prefer Flatpak, then Homebrew, then a user-level install.
- **Plain bash.** Use `#!/usr/bin/env bash` and `set -euo pipefail`. Print short, clear messages. Exit non-zero on real failure.
- **No sudo unless needed.** When a script does need it, say so in its comment header.
- Each script starts with a comment header saying what it installs, how, and how it checks whether the app is already there.

## Layout

```
apply.sh            # reads profile, runs each listed script in order
profile.example     # committed; every app listed, most commented out
profile             # the machine's own copy; NOT committed
.gitignore          # contains: profile
README.md           # overview, setup steps and script rules
scripts/
  chrome.sh
old/                # previous scripts, kept for reference until converted
```

## Profile format

- One script name per line.
- A line starting with `#` is off.
- Blank lines and `# ---` headings are ignored and can be used to group apps by layer (Platform, Company standard, Personal, Project).

Example:

```
# --- Personal ---
chrome
# spotify
```

## apply.sh behaviour

- Fails with a clear message if `profile` doesn't exist ("copy profile.example to profile first").
- For each active line, runs `scripts/<name>.sh`.
- If a listed script doesn't exist, prints an error for that name and carries on with the others.
- Prints a summary at the end: done / already installed / failed.
- Exits non-zero if anything failed.

## Task 1 (this task)

1. Move every existing script and loose setup file into `old/`. Leave `INSTALL.md`, `README.md` and `.git` where they are.
2. Create `apply.sh`, `profile.example` and `.gitignore` as described above.
3. Create `scripts/chrome.sh`:
    - installs Google Chrome from Flathub (`com.google.Chrome`),
    - adds the Flathub remote first if it's missing,
    - checks with `flatpak info com.google.Chrome` and skips if it's already installed.
4. Put `chrome` in `profile.example`, uncommented, under a `# --- Personal ---` heading.

## Decisions

- 2026-12-12: new root README.md gives the high-level overview, setup steps and script rules, and replaces INSTALL.md (removed). The previous README is kept as `old/README.md`.
- `apply.sh` counts a script as "already installed" when its output contains that phrase, since both cases exit 0.
- 2026-12-12: Chrome extensions (bitwarden, pip, dark-reader) are one script each. Each opens its Web Store page and you click "Add to Chrome" (no force-install policy, so they stay removable). Check: `Extensions/<id>` folder in any Chrome profile.
- 2026-12-12: Bitwarden is an AppImage, not Flatpak (must not be sandboxed); its script also updates it. Exception recorded in docs/features/setup-scripts.md at the user's request.
- 2026-12-12: Chromium stays vanilla (no extensions) to test sites as customers see them.
- 2026-12-12: `bitwarden-ssh-agent` script points SSH_AUTH_SOCK at Bitwarden's socket (`~/.bitwarden-ssh-agent.sock`) through `~/.config/environment.d/` (desktop apps such as PhpStorm) and `~/.bashrc.d/` (terminals). On the new machine the session pointed at the system's empty ssh-agent, so ssh never asked Bitwarden. Turning on Bitwarden's SSH agent stays a manual setting in Bitwarden.
- 2026-12-12: no script for switching plain Aurora to Aurora DX (needed for Docker). It's a one-time fix for a wrong install, needs two reboots, and Aurora's recipes (`ujust devmode`, `ujust dx-group`) ask questions, so a script would have to copy their steps. It's a manual README step instead (step 4). On the first target machine `ujust dx-group` left the docker group empty; README step 4 keeps `ujust dx-group` (hoping it's fixed upstream) with `sudo usermod -aG docker,incus-admin,libvirt,dialout $USER` as the fallback, which worked. Found on the first target machine, which was installed with plain Aurora.
- 2026-12-15: `google-drive` script mounts Google Drive at `~/GoogleDrive` with rclone (in the Aurora image) and a systemd user service. The Google OAuth Client ID and Secret are kept in Bitwarden and pasted in by hand on each new machine; the script asks for them. The sign-in token is not saved in Bitwarden, since each machine gets its own by signing in.
- 2026-12-19: `virt-manager` script gets Virtual Machine Manager ready to use. The app, QEMU and libvirt are already in the Aurora DX image, so it checks they are there and turns on the libvirt services and default network if they are off. Downloading an ISO and creating the VM stay manual, at the user's request.
- 2026-12-21: `localsend` script installs LocalSend from Flathub. It leaves the firewall alone: LocalSend needs port 53317 (TCP and UDP), which the default FedoraWorkstation zone already allows.

## Done when

- On a fresh Aurora install: `cp profile.example profile && ./apply.sh` installs Chrome.
- Running `./apply.sh` again prints that Chrome is already installed and changes nothing.
- `git status` doesn't show `profile`.
- No committed file contains anything private.

## Next apps (not yet; one at a time when asked)

Bitwarden, JetBrains Toolbox / PHPStorm, NoMachine, Firefox, distroboxes (Ubuntu 22, Ubuntu 24).