# PhotoCraft

PhotoCraft is a free, open-source layered photo editor by ArtCraft that reads and writes PSD files. We use it for two things:

1. as a normal desktop app,
2. as an engine that scripts and AI agents can drive to change **one layer at a time** in a designer's PSD.

- App page: https://getartcraft.com/apps/photocraft
- Source: https://github.com/storytold/photocraft
- Checked with version 0.24.6 (early alpha). Recheck the limitations below after an update.

Origin: 2026-12-25, asked for a way to control a photo editor through commands; agreed on the Flatpak with a limited folder, and confirmed the idea on a real PSD the same day.

## Status

- **Built:** the install script, `scripts/photocraft.sh`, and the `photocraft-cli` command.
- **Tried by hand:** single-layer edits and new layers (see "What we tested").
- **Not built:** the job runner that checks, edits and verifies automatically. It gets its own spec; the ideas for it are under "Concept".

## Install

Turn on `photocraft` in `profile` and run `./apply.sh`, or run `bash scripts/photocraft.sh`. It is on by default in `profile.example`. PhotoCraft is early alpha, so work on copies of important files.

The script:

- installs the Flatpak `ai.storyteller.photocraft` system-wide from ArtCraft's own signed repo (it isn't on Flathub),
- tightens the sandbox (next section),
- writes `~/.local/bin/photocraft-cli`, a wrapper that runs the command line inside the Flatpak.

Updates come with `flatpak update`.

### Why the Flatpak

- **Build from source:** needs a Rust toolchain and a rebuild for every release. Only worth it to change the code.
- **AppImage:** has the same command line and no sandbox, but needs its own update step. This is the fallback if scripts must reach files all over the disk.
- **RPM:** needs `rpm-ostree` layering, which this repo avoids.

The sandbox doesn't block API control. It only limits which files PhotoCraft can reach.

## Folder access (Flatpak)

After the install, PhotoCraft can open **none** of your own work folders from the command line. You allow each one by hand. The folder is not written in the script, because this repo is public.

Use full paths. `--user` means the setting is for your user only and needs no sudo.

```bash
APP=ai.storyteller.photocraft

# Allow a folder (read and write)
flatpak override --user --filesystem="$HOME/path/to/folder" $APP

# Allow a folder, read only
flatpak override --user --filesystem="$HOME/path/to/folder:ro" $APP

# Take a folder away again
flatpak override --user --nofilesystem="$HOME/path/to/folder" $APP

# See what you have set, and what applies in total
flatpak override --user --show $APP
flatpak info --show-permissions $APP
```

- Restart PhotoCraft after a change; a running app keeps its old permissions.
- Allow the smallest folder that works, not your whole home folder.
- A folder that isn't allowed shows up as `No such file or directory`, even though the file exists.
- **Don't use `flatpak override --user --reset`.** It also removes the protections the script set.
- File > Open and File > Save in the app can still use any file you pick yourself.

What the script sets, and why:

- **No access to Documents and Pictures.** The Flatpak allows them by default.
- **No `org.freedesktop.Flatpak`.** It lets an app run commands outside the sandbox. PhotoCraft has it for its own updater, which `flatpak update` replaces.

### Three fences

A script has to get through all three:

1. **Flatpak permission:** set once with the commands above. Applies to everything PhotoCraft does.
2. **Read root** (`--automation-read-root`): given at each launch of the MCP server or control channel. Can be repeated.
3. **Write root** (`--automation-write-root`): given at each launch; only one. Point it at the current job's output folder, so the master can't be overwritten.

Leaving out a root denies that direction completely. `run`, `convert` and `info` don't use the roots; only the Flatpak permission limits them.

**These fences hold PhotoCraft, not the AI agent.** An agent in a normal terminal has its own file access and has to be restricted separately.

## How the API works

Everything in PhotoCraft (menus, tools, dialogs) runs a named command, such as `layer.setProps`. There are three ways to run them.

### 1. One-off commands: `photocraft-cli`

Best for simple edits in shell scripts.

```bash
photocraft-cli info file.psd                      # layer tree as JSON
photocraft-cli convert in.psd out.psd             # open and save as a new file
photocraft-cli commands --filter opacity          # find a command
photocraft-cli commands layer.setProps            # its parameters
photocraft-cli run in.psd --cmd layer.setProps --params '{"layer":5,"opacity":0.5}' --out out.psd
```

`run` refuses to save over its input file unless you pass `--in-place`. Don't pass it.

### 2. MCP server, headless: `photocraft-cli mcp --headless`

Best for AI agents and the future runner. It needs no window, and it can place and swap images. It speaks JSON-RPC, one message per line, on standard input and output.

```json
{
  "mcpServers": {
    "photocraft": {
      "command": "photocraft-cli",
      "args": ["mcp", "--headless",
               "--automation-read-root", "/full/path/job",
               "--automation-write-root", "/full/path/job/output"]
    }
  }
}
```

Always pass `--headless`. Without it, the server may connect to the app window you have open. The write root must already exist.

The tools we used:

- `doc_open`, `doc_save`, `doc_close`: open a file, save it to a new path, close it.
- `doc_inspect`: the layer tree with IDs, names, kinds, visibility, opacity and position.
- `command_run`: run any named command, such as `layer.select` or `layer.setProps`.
- `doc_place`: add an image as a new layer above the selected one. Pass `fit: false` and `center: [x, y]` to place it exactly.
- `doc_replace_smart_object`: swap the image inside a Smart Object.
- `doc_export_layers` with `visible_only: false`: one PNG per layer, for comparing. `doc_export`: the flattened picture.

### 3. The open app: `photocraft --control <port>`

A control channel into the running app, on `127.0.0.1` only and protected by a token. Not tried yet. Upstream says image placing and swapping are refused in this mode.

### Steps for adding a new layer

1. Open the master with a read root, and find the target layer **by name**.
2. Select the layer the new one should sit above.
3. `doc_place` the image, then rename the layer to `EDIT_<something>`.
4. Save to a **new file** in the output folder. Never save over the master.
5. Reopen the saved file, export every layer and compare them with the original.
6. Look at the picture. A person approves it.

## Concept: layer-safe editing

The goal is an AI that helps in the middle of a designer's work without regenerating or flattening the image.

1. **Design (human):** build the layered PSD and name the editable layers.
2. **Request (human and AI):** agree on the change, naming exact layers.
3. **Check (code):** validate the file and the whole request before any edit.
4. **Edit (code):** work on a copy.
5. **Verify (code):** confirm nothing outside the target layers changed.
6. **Finish (human):** review, adjust, ship.

Rules:

- **Fail loudly, never guess.** If the target layer is unclear, stop with an error. Never pick a similar layer and carry on.
- **Only touch `EDIT_` layers.** Their names are unique in the file. A brand layer never starts with `EDIT_`.
- **Prefer a new layer** to changing an existing one. The original stays intact and the change can be hidden or deleted.
- **The master is never written.** Each run saves into its own new folder, which doubles as a simple version history: to undo, go back to an earlier run or the master.
- **People and the agent take turns.** They never edit the same open document at once.
- **A person approves the picture.** "Only the target changed" doesn't mean the change is right.

Later: a proper version control for these files. Saving a SHA-256 of the master and each result would let it link versions. PSDs are large, so plain Git is a poor fit.

## What we tested (2026-12-25)

On a real 9-layer PSD (3341 x 1747), headless. "Identical" means every pixel of every other layer, compared from the saved file.

- **Open and save, no edits:** all layers identical.
- **Change one layer's opacity:** the other layers identical.
- **Recolour a pixel layer:** the others identical, but the colour came out wrong (see below).
- **Change text:** the others identical, but the font was replaced (see below).
- **Swap an image through a Smart Object:** the others identical.
- **Add a new layer** (a glass panel, then a replacement part on top of it): all existing layers identical, and the result approved.
- **Refused, as it should be:** saving over the master, opening a file outside the read root, and naming a layer that doesn't exist.

## Limitations

Accepted for now:

- **Locks are only partly useful.** `doc_inspect` doesn't report them. PhotoCraft refused a pixel edit on a locked layer, but allowed an opacity change. The `EDIT_` name is the real safeguard.
- **Layer IDs change** when a file is saved and reopened. Refer to layers by name, and look up the ID each time.
- **A command can succeed with the wrong result.** Recolouring with `colorize` and a negative hue gave red instead of blue, with no error. Its own help says hue goes to 360, but values above 180 are refused.
- **Missing fonts are only a warning.** Editing a text layer then redraws all of its text in a substitute font. Treat that warning as an error for text edits.
- **Image swaps don't scale to fit.** The new image must have the same pixel size as the old contents, or the layer changes size.
- **Duplicated Smart Objects share their image.** From the source code, not tested: swapping one swaps them all. Refuse the swap if `smartContents.instances` is above 1.
- **Converting a layer to a Smart Object** changes its ID and builds its mask into the image.
- **Batches are not undone when a step fails** (upstream docs). Always work on a copy.
- **Layer exports never overwrite files** (upstream docs). Use a new folder for each run.
- **Dropping files onto the window doesn't work on Wayland** (upstream docs). Use File > Open or paste.

About the pictures themselves:

- **Layers can depend on each other.** A shadow layer may hold its own copy of the object, so swapping only the object shows the old one behind it. A request must name every layer involved.
- **Replacing a part takes a patch.** The new layer also has to hide the old part and rebuild what was behind it, and that is a guess. If the object underneath moves, the layer has to be redone.

Not checked yet:

- Opening the results in Photoshop.
- Locks saved by Photoshop.
- Working on files in the Google Drive folder. Test on a local copy first.
- Controlling the open app.

## Testing

### Install and sandbox

**Intent:** PhotoCraft installs unattended and can only reach folders that were allowed on purpose.

**Surfaces:**
- `scripts/photocraft.sh`
- `~/.local/bin/photocraft-cli`

#### Scenarios

- [x] The app installs system-wide from ArtCraft's repo (checked 2026-12-25).
- [ ] A second run changes nothing and reports "already installed".
- [x] After the install, Documents, Pictures and running commands outside the sandbox are blocked (checked 2026-12-25).
- [x] A folder allowed before the install stays allowed (checked 2026-12-25).
- [x] `photocraft-cli` can't open a file outside the allowed folders (checked 2026-12-25).
- [ ] If another `photocraft-cli` already exists in `~/.local/bin`, the script stops and leaves it alone.

### Layer-safe edits

**Intent:** An edit changes only the layers it names, and never the master.

**Surfaces:**
- `photocraft-cli run`
- `photocraft-cli mcp --headless`

#### Scenarios

- [x] Opening and saving a PSD leaves every layer identical (checked 2026-12-25).
- [x] Changing one layer leaves the others identical (checked 2026-12-25).
- [x] Adding a new layer leaves all existing layers identical (checked 2026-12-25).
- [x] Saving over the master is refused when it is outside the write root (checked 2026-12-25).
- [x] Naming a layer that doesn't exist gives an error (checked 2026-12-25).
- [ ] The saved PSD opens in Photoshop with its layers intact.
- [ ] Swapping one of two duplicated Smart Objects is refused or changes only the intended one.
