# Linux machine setup

Scripts that take a clean Aurora DX install (Fedora Silverblue-based) to a working machine.

Each machine gets a `profile` listing the apps it should have. `./apply.sh` runs one script per app. Every script checks first, so running it again changes nothing.

## How it works

```
apply.sh            reads profile, runs scripts/<name>.sh for each active line
profile.example     every available app; copy it to profile
profile             this machine's own list (not committed)
scripts/<name>.sh   one script per app; <name> is exactly what goes in the profile
old/                previous scripts, kept for reference until converted
```

Profile format: one script name per line. A line starting with `#` is off. Blank lines and `# --- Heading ---` lines are ignored.

```
# --- Personal ---
chrome
# spotify
```

At the end, `apply.sh` prints what was done, what was already installed, and what failed. It exits non-zero if anything failed.

## Setting up a new machine

1. **Install Aurora DX** from a USB stick. On the first boot, if Secure Boot is on, choose **Enroll MOK**, then **Continue**, then **Yes**. Enter the password `universalblue` (nothing shows while you type; the keyboard is US layout here), then **Reboot**.
2. **Turn on disk encryption** in the installer: tick **Encrypt my data** and set a strong passphrase. This can't be added later without wiping the machine.
3. **Create your user** with a password. Leave automatic login off.
4. **Set up Aurora DX** (the developer image, which has Docker). First check whether it's already on:

   ```bash
   rpm-ostree status --booted | grep aurora-dx
   ```

   If that prints nothing, plain Aurora was installed. Set up Aurora DX by hand (the recipes ask questions, so there is no script for this):

   ```bash
   ujust devmode      # answer yes to switching; the dev flatpaks and fonts questions are optional
   # reboot
   ujust dx-group     # adds you to the docker group (and incus-admin, libvirt, dialout)
   # reboot
   docker info        # should work without sudo
   ```

   If `docker info` says `permission denied`, `ujust dx-group` didn't add you to the groups (`getent group docker` shows no user; seen on 2026-12-12). Add yourself, then log out and back in:

   ```bash
   sudo usermod -aG docker,incus-admin,libvirt,dialout $USER
   ```

5. **Get this repo** (public, so no SSH key is needed):

   ```bash
   git clone https://github.com/sacha-lewis/linux
   cd linux
   ```

6. **Make your profile**, then open `profile` and remove the `#` in front of what this machine should get:

   ```bash
   cp profile.example profile
   ```

7. **Apply it:** `./apply.sh`
8. **Run it again:** `./apply.sh` should report everything as already installed. If it tries to install something again, that script needs fixing.
9. **Reboot and sign in** to the services where your data lives (Bitwarden, GitHub, Google Drive, and so on).

## Anything you did by hand

Write it down here. Each manual step is a script still waiting to be written.

## Rules for scripts

- **Public repo:** no secrets, tokens, passwords, client names, server addresses or personal emails.
- **Safe to run twice:** check whether the app is already installed. If it is, print `<name>: already installed` and exit 0. `apply.sh` looks for that phrase.
- **Install source:** follow the install source order in [docs/features/setup-scripts.md](docs/features/setup-scripts.md) (Aurora first, then Flatpak, Homebrew, custom code). Exceptions, such as Bitwarden as an AppImage, are listed there with the reason.
- **Plain bash:** `#!/usr/bin/env bash` and `set -euo pipefail`, short clear messages, non-zero exit on real failure.
- **No sudo unless needed**, and say so in the script's comment header.
- Each script starts with a comment header: what it installs, how, and how it checks whether it's already there.
