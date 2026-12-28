#!/usr/bin/env bash
# Installs: Guake drop-down terminal and its KDE menu entries.
# How:      Extract signed Fedora RPMs under ~/.local. No Aurora recipe,
#           Flathub app or Homebrew formula. No sudo or system layering.
# Check:    Compare our RPM versions with Fedora on each run. Leave other
#           Guake installs alone. Test replacements before swapping directories.
set -euo pipefail

app="$HOME/.local/opt/guake"
bin="$HOME/.local/bin/guake"
menu="$HOME/.local/share/applications"

updating=false
if [[ ! -L "$app" && -f "$app/guake" && -L "$bin" && $(readlink "$bin") == "$app/guake" ]]; then
    updating=true
    for entry in guake.desktop guake-prefs.desktop; do
        if [[ $(readlink "$menu/$entry") != "$app/usr/share/applications/$entry" ]]; then
            echo "guake: unexpected menu link $menu/$entry, leaving installation alone" >&2
            exit 1
        fi
    done
elif command -v guake >/dev/null; then
    echo "guake: already installed (managed separately)"
    exit 0
else
    for path in "$app" "$bin" "$menu/guake.desktop" "$menu/guake-prefs.desktop"; do
        if [[ -e "$path" || -L "$path" ]]; then
            echo "guake: refusing to replace $path" >&2
            exit 1
        fi
    done
fi

mkdir -p "$(dirname "$app")" "$(dirname "$bin")" "$menu"
work=$(mktemp -d "$HOME/.local/opt/.guake.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
dnf=(dnf5 -q --repo=fedora --repo=updates --setopt='*.skip_if_unavailable=False')
packages=(guake.noarch "keybinder3.$(uname -m)")
manifest="$app/.rpm-versions"
if [[ -s "$manifest" ]]; then
    mapfile -t packages_to_check < <(cut -d' ' -f1 "$manifest")
else
    packages_to_check=("${packages[@]}")
fi

echo "guake: checking Fedora for updates"
if ! "${dnf[@]}" --refresh repoquery --latest-limit=1 --queryformat '%{name}.%{arch} %{evr}\n' \
    "${packages_to_check[@]}" > available || ! grep -q '^guake\.noarch ' available; then
    if $updating && "$bin" --version >/dev/null; then
        echo "guake: already installed (could not check for updates)"
        exit 0
    fi
    echo "guake: could not find Guake in Fedora" >&2
    exit 1
fi

if [[ -s "$manifest" ]]; then
    # Compare RPM epochs, versions and releases, including Fedora rebuilds.
    compare_versions() {
        /usr/bin/python3 - "$manifest" "$1" <<'PYTHON'
import rpm
import sys

def versions(path):
    with open(path) as rows:
        return {name: rpm.ver(evr) for name, evr in map(str.split, rows)}

old, new = map(versions, sys.argv[1:])
common = old.keys() & new.keys()
if any(new[name] < old[name] for name in common):
    sys.exit("guake: refusing a package downgrade")
print("update" if any(new[name] > old[name] for name in common) else "current")
PYTHON
    }
    status=$(compare_versions available)
    if [[ $status == current ]] && "$bin" --version >/dev/null 2>&1; then
        echo "guake: already installed (up to date)"
        exit 0
    fi
fi

# The first run after the original installer rebuilds once to record exact RPMs.
echo "guake: downloading Fedora packages"
"${dnf[@]}" download --resolve "${packages[@]}"
rpmkeys --checksig ./*.rpm
mkdir payload
rpm -qp --qf '%{NAME}.%{ARCH} %{EVR}\n' ./*.rpm > payload/.rpm-versions
if [[ -s "$manifest" ]]; then
    compare_versions payload/.rpm-versions >/dev/null
fi
for package in ./*.rpm; do
    rpm2cpio "$package" | (cd payload && cpio -idm --quiet)
done

# Wayland gives global shortcuts to the desktop. Leave occupied keys alone.
schemas=payload/usr/share/glib-2.0/schemas
desktop=payload/usr/share/applications/guake.desktop
if $updating; then
    # Keep the original desktop integration even when run outside KDE.
    if [[ -f "$app/usr/share/glib-2.0/schemas/90-guake.gschema.override" ]]; then
        cp "$app/usr/share/glib-2.0/schemas/90-guake.gschema.override" "$schemas/"
    fi
    if grep -qx 'X-KDE-Shortcuts=F12' "$menu/guake.desktop"; then
        echo "X-KDE-Shortcuts=F12" >> "$desktop"
    fi
elif [[ ${XDG_SESSION_TYPE:-} == wayland && ${XDG_CURRENT_DESKTOP:-} == *KDE* ]]; then
    cat > "$schemas/90-guake.gschema.override" <<'EOF'
[guake.keybindings.global]
show-hide='disabled'
show-focus='disabled'
[guake.general]
use-popup=false
EOF
    # Qt::Key_F12
    if [[ $(busctl --user call org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel \
        isGlobalShortcutAvailable is 16777275 guake.desktop) == "b true" ]]; then
        echo "X-KDE-Shortcuts=F12" >> "$desktop"
    else
        echo "guake: assign a shortcut in KDE System Settings > Keyboard > Shortcuts"
    fi
fi
glib-compile-schemas --strict "$schemas"

# Keep package paths local to Guake so shells it launches inherit normal paths.
cat > payload/guake <<'PY'
#!/usr/bin/python3 -I
import sys
from pathlib import Path
import gi

root = Path(__file__).resolve().parent / "usr"
sys.path.insert(0, str(root / "lib" / f"python{sys.version_info.major}.{sys.version_info.minor}" / "site-packages"))
repo = gi.Repository.get_default()
repo.prepend_search_path(str(root / "lib64/girepository-1.0"))
repo.prepend_library_path(str(root / "lib64"))

import warnings
with warnings.catch_warnings():
    warnings.filterwarnings("ignore", message="pkg_resources is deprecated as an API", module="guake.paths")
    import guake.paths as paths
for key in ("LOCALE_DIR", "IMAGE_DIR", "GLADE_DIR", "SCHEMA_DIR", "GUAKE_THEME_DIR", "LOGIN_DESTOP_PATH"):
    setattr(paths, key, getattr(paths, key).replace("/usr/", str(root) + "/"))

# A menu launch should show the first terminal, then toggle it on later launches.
if len(sys.argv) == 1:
    import dbus
    if not dbus.SessionBus(private=True).name_has_owner("org.guake3.RemoteControl"):
        sys.argv.append("--show")

from guake.main import exec_main
sys.exit(exec_main())
PY
chmod +x payload/guake
payload/guake --version

for entry in payload/usr/share/applications/guake*.desktop; do
    sed -i -e "s|^Icon=guake$|Icon=$app/usr/share/pixmaps/guake.png|" \
           -e "s|^TryExec=guake$|TryExec=$bin|" \
           -e "s|^Exec=guake|Exec=\"$bin\"|" "$entry"
done
for entry in guake.desktop guake-prefs.desktop; do
    desktop-file-validate "payload/usr/share/applications/$entry"
done
if $updating; then
    mv --exchange -T payload "$app"
    echo "guake: updated (quit and reopen Guake to use the new files)"
    exit 0
fi
mv -T payload "$app"
ln -s "$app/guake" "$bin"
for entry in "$app"/usr/share/applications/guake*.desktop; do
    ln -s "$entry" "$menu/"
done
echo "guake: installed"
