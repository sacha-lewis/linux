# Setup scripts

Profile-driven scripts that set up an Aurora DX machine (see the root `README.md` for the overview and how to run them).

## Rules

### Install source order

Each script installs its app from the first source that offers it, in this order:

1. **What Aurora already provides:** something in the image, or a `ujust` recipe. Call the recipe; don't copy its steps, since Aurora maintains it.
2. **Flatpak** (Flathub).
3. **Homebrew.**
4. **Custom code** (download, user-level install) as a last resort.

Don't use `rpm-ostree` layering unless the task explicitly asks for it.

A `ujust` recipe is only used if it runs without prompts when called from a script. If it prompts, the script doesn't use it.

Origin: 2026-12-12, agreed while adding JetBrains Toolbox, which Aurora provides as `ujust install-jetbrains-toolbox`.

### Exceptions to the install source order

Each exception is listed here, with the reason, and noted in the script's header.

| App | Installed as | Instead of | Why |
|---|---|---|---|
| Bitwarden (`scripts/bitwarden.sh`) | AppImage in `~/Applications`, from Bitwarden's own update feed | Flatpak (`com.bitwarden.desktop`) | Bitwarden must not be sandboxed: it talks to other apps, e.g. as the SSH agent for git and PhpStorm. |
| Claude Code (`scripts/claude-cli.sh`) | Anthropic's native installer, `~/.local/bin/claude` | Homebrew cask `claude-code` (Aurora's `ujust bbrew` shows menus, so it can't be used) | Anthropic's recommended install; Claude Code updates itself, while the cask lags behind. |
| PhotoCraft (`scripts/photocraft.sh`) | Flatpak from ArtCraft's own repo | Flatpak from Flathub | It isn't on Flathub. Details: [photocraft.md](photocraft.md). |
| VectorCraft (`scripts/vectorcraft.sh`) | Flatpak from ArtCraft's own repo | Flatpak from Flathub | It isn't on Flathub. Details: [vectorcraft.md](vectorcraft.md). |
| FilmCraft (`scripts/filmcraft.sh`) | Flatpak from ArtCraft's own repo | Flatpak from Flathub | It isn't on Flathub. Details: [filmcraft.md](filmcraft.md). |
| Hex (`scripts/hex.sh`) | Anomaly's own installer, `~/.local/bin/hex`, stable releases only | Flatpak or Homebrew | It isn't on either (Homebrew's `hex` is an unrelated hexdump tool). Hex updates itself. |
| Hermes (`scripts/hermes-agent.sh`) | Nous Research's own installer, in `~/.hermes-private` | Flatpak or Homebrew | It is the install method Hermes documents for Linux. Details: [hermes.md](hermes.md). |
| DigiAI (`scripts/digi-ai.sh`) | Hermes' own container image from Docker Hub, run with Podman | Flatpak or Homebrew | It has to run in a locked-down container. Details: [digi-ai.md](digi-ai.md). |
| audible-cli (`scripts/audible-cli.sh`) | `uv tool install` from PyPI, with its own Python 3.14; `uv` itself comes from Homebrew | Flatpak or Homebrew | Homebrew doesn't have it, and `uv` is the install its author recommends. It doesn't support Aurora's Python 3.15. |

Origin: 2026-12-12, decided while adding Bitwarden and Claude Code.

### Bitwarden updates

The app's own updater did not keep the AppImage current (this machine was on 2026.9.0 with 2026.11.1 out), so `scripts/bitwarden.sh` also updates it:

- It reads the latest version, file name and SHA-512 from `https://artifacts.bitwarden.com/desktop/latest-linux.yml` (the feed the app itself uses).
- The installed version is recorded in `~/Applications/.Bitwarden.AppImage.version`. If it matches the latest, nothing changes.
- A newer version is downloaded, checked against the SHA-512, and only then replaces the old AppImage. A running Bitwarden keeps the old version until it is restarted.
- If the feed can't be reached, an existing install is left alone and the script still succeeds.

## Testing

### Install source order

**Intent:** Apps come from the most maintained source available, and scripts run unattended.

**Surfaces:**
- `scripts/*.sh`

#### Scenarios

- [ ] An app Aurora provides (image or `ujust` recipe) is installed through Aurora's recipe, not copied install steps.
- [ ] A `ujust` recipe used by a script completes without prompting when run with no terminal input.
- [x] `ujust install-jetbrains-toolbox` runs without prompts (checked 2026-12-12 on a machine where Toolbox was already installed).
- [ ] Every script that doesn't follow the order is listed under "Exceptions to the install source order", and says so in its header.

### Bitwarden install and updates

**Intent:** Bitwarden is installed unsandboxed and kept on the latest version, safely.

**Surfaces:**
- `scripts/bitwarden.sh`

#### Scenarios

- [x] On a fresh home folder, the latest AppImage is downloaded, its checksum checked, and a menu entry with icon added (checked 2026-12-12).
- [x] A second run with the latest version installed changes nothing and reports "already installed" (checked 2026-12-12).
- [ ] When a newer version is out, it replaces the old AppImage and updates the recorded version.
- [ ] A download whose checksum doesn't match is thrown away and the installed AppImage is left unchanged.
- [ ] With no network, an existing install is reported as installed and the script exits 0.

### Hex install

**Intent:** Hex (voice dictation) installs unattended, from stable releases only.

**Surfaces:**
- `scripts/hex.sh`

#### Scenarios

- [x] On a fresh home folder, the stable release installs without questions (checked 2026-12-30, version 3.9.1).
- [x] A second run changes nothing and reports "already installed" (checked 2026-12-30).
- [ ] After `hex model install`, dictating types the text into the active window on Aurora's desktop.
- [ ] Hex starts by itself after logging in.

### audible-cli install

**Intent:** audible-cli installs unattended and doesn't depend on Aurora's own Python version.

**Surfaces:**
- `scripts/audible-cli.sh`

#### Scenarios

- [x] With neither `uv` nor audible-cli installed, both install without questions and `audible --version` runs (checked 2027-01-01, version 0.6.0).
- [x] A second run changes nothing and reports "already installed" (checked 2027-01-01).
- [ ] After `audible quickstart`, `audible library list` shows the account's library.
