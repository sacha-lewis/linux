# VectorCraft

VectorCraft is a free, open-source vector drawing app by ArtCraft, in the style of Illustrator. It is the companion to [PhotoCraft](photocraft.md): logos, text and shapes here, photos and PSD layers there.

- App page: https://getartcraft.com/apps/vectorcraft
- Source: https://github.com/storytold/vectorcraft
- Checked with version 0.27.0 (alpha).

Origin: 2026-12-25, asked for the vector app next to PhotoCraft; agreed to install it the same way.

## Install

Turn on `vectorcraft` in `profile` and run `./apply.sh`, or run `bash scripts/vectorcraft.sh`. The script works like the PhotoCraft one: a system-wide Flatpak (`ai.storyteller.vectorcraft`) from ArtCraft's own repo, a tightened sandbox, and a `~/.local/bin/vectorcraft-cli` command.

The sandbox differs in one way: VectorCraft only asks for Pictures by default, so that is what the script removes.

## Folder access

The commands and rules are in [photocraft.md, "Folder access (Flatpak)"](photocraft.md#folder-access-flatpak). Use `ai.storyteller.vectorcraft` as the app name. Each app has its own list: a folder allowed for PhotoCraft is not allowed for VectorCraft.

## Commands

```bash
vectorcraft-cli run --in file.svg --export file.pdf      # convert
vectorcraft-cli --help                                   # everything else
vectorcraft-cli mcp --headless \
  --automation-read-root /full/path/job \
  --automation-write-root /full/path/job/output          # MCP server for AI agents
```

The options are not the same as `photocraft-cli`: `run` takes `--in` and `--export`, not a file name and `--out`.

## Limitations

From the upstream README, not tested here:

- **Exchanging `.ai` files with Illustrator isn't reliable yet.** Saving can turn some effects and live objects into plain artwork. Keep the original `.ai`, and prefer SVG or PDF for hand-over.
- Dropping files onto the window doesn't work on Wayland. Use File > Open.

## Testing

### Install and sandbox

**Intent:** VectorCraft installs unattended and can only reach folders that were allowed on purpose.

**Surfaces:**
- `scripts/vectorcraft.sh`
- `~/.local/bin/vectorcraft-cli`

#### Scenarios

- [ ] The app installs system-wide from ArtCraft's repo.
- [ ] A second run changes nothing and reports "already installed".
- [ ] After the install, Pictures and running commands outside the sandbox are blocked.
- [ ] `vectorcraft-cli` can't open a file outside the allowed folders.
- [x] An SVG in an allowed folder exports to PDF (checked 2026-12-25 with a temporary install).

### Illustrator files

**Intent:** Know what survives before using it on real work.

**Surfaces:**
- `vectorcraft-cli run`

#### Scenarios

- [ ] A real `.ai` file opens with its layers, text and colours intact.
- [ ] A saved file opens in Illustrator and looks the same.
