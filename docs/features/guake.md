# Guake

[Guake](https://github.com/Guake/guake/blob/master/README.rst) is a drop-down terminal. Enable `guake` in `profile` and run `./apply.sh`, or run `bash scripts/guake.sh`.

## Using Guake

On KDE Wayland, press F12 or open Guake Terminal from the application menu. The first launch shows the terminal. Subsequent launches toggle it. Guake runs on demand. Use Guake Preferences or `guake -p` for terminal settings.

KDE handles the global shortcut because Guake's X11 key binding failed under Wayland. If F12 is already assigned, the installer leaves it alone. Choose a key for Guake Terminal in System Settings > Keyboard > Shortcuts.

## Installation

Aurora, Flathub and Homebrew had no Guake package on 2026-12-27. The script downloads Fedora RPMs and missing dependencies with DNF, verifies signatures and extracts them under `~/.local/opt/guake`. It links the launcher into `~/.local/bin` and two desktop entries into `~/.local/share/applications`. No system packages or startup services are added.

## Updates

Run `./apply.sh` with `guake` enabled in your profile, or `bash scripts/guake.sh` for Guake alone. Updates happen when you run the script. There is no background timer.

The first run upgrades the original installer once to record the exact RPM versions in `~/.local/opt/guake/.rpm-versions`. Later runs check Fedora for newer Guake and bundled dependency packages, including Fedora rebuilds. If the launcher breaks after a Python upgrade, the script attempts a fresh build.

The script checks signatures, tests the replacement launcher and validates menu entries before swapping directories. Preferences and session data stay in place. Quit and reopen a running Guake after an update. If Fedora is unreachable, the script keeps a working copy and reports the skipped check. A failed replacement leaves the existing install in place and reports failure.

## Testing

### Installation and launch

**Intent:** Install once and open a host shell from KDE.

**Surfaces:**
- `scripts/guake.sh`
- `profile.example`
- KDE Guake Terminal shortcut

#### Scenarios

- [x] An unattended user install verifies the RPMs and reports Guake 3.7.0 on Aurora 45.
- [x] A second run reports "guake: already installed".
- [x] Both desktop entries pass desktop-file-validate.
- [x] With F12 free, KDE registers Guake. Invoking the action starts Bash and invoking it again reuses the same process.
- [ ] Physical F12 presses show and hide the terminal over a Wayland application.
- [ ] A previously assigned F12 shortcut is preserved.

### Updates

**Intent:** Keep the local Guake install current without interrupting a working terminal.

**Surfaces:**
- `./apply.sh`
- `scripts/guake.sh`

#### Scenarios

- [x] An existing install gains package tracking once and retains the F12 menu entry.
- [x] Unchanged versions skip replacement. A newer Fedora release of the same Guake version triggers replacement.
- [x] An unavailable repository leaves a working installation usable.
- [x] A corrupt download or downgrade fails without replacing the existing installation.
- [ ] A Fedora Python upgrade triggers a successful rebuild if the old launcher fails.

Update and failure cases were simulated in a temporary home with Fedora RPMs and a Guake-only profile.
