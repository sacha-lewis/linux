# NoMachine Player (viewer only) script

Parked on 2026-12-12 to come back to later.

## Request

Add a script for NoMachine: **only the viewer, NOT the server/service**.

## What we found

- The viewer-only product is **NoMachine Player** (it was called "Enterprise Client" before v10.2). Latest at the time: 10.3.10_1.
  - Download page: https://download.nomachine.com/download/?id=4&platform=linux
  - Install guide: https://kb.nomachine.com/DT07X00338 (NoMachine Player version 10 - Installation and Configuration Guide)
  - The page gives an MD5 for each package; no SHA.
- No Flatpak, Homebrew package or Aurora `ujust` recipe exists, so either option below is an exception to the install source order (`docs/features/setup-scripts.md`).
- The machine this was found on has the **full** NoMachine 9.8.2 (server included) layered with `rpm-ostree` as a local package (`rpm-ostree status` shows `LocalPackages: nomachine-9.8.2-1.x86_64`). Its `nxserver` service is inactive.

## Options to decide between

1. **tar.gz into /opt.** Unpack to `/opt/NX` (writable on Aurora, survives OS updates), then run NoMachine's installer with `NX_INSTALL_PREFIX=/opt`, as the install guide shows. Needs sudo, no reboot. Untested; can't be tried safely on a machine that already has NoMachine in `/usr/NX`.
2. **rpm-ostree layering** of the Player `.rpm`, the way the full package was installed. Needs sudo and a reboot; goes against "no rpm-ostree layering unless asked".

## Open questions

- Which option.
- Whether to replace the full layered package on the existing machine with the Player.
