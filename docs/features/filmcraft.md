# FilmCraft

FilmCraft is a free, open-source video editor by ArtCraft, in the style of Premiere Pro. It is the video companion to [PhotoCraft](photocraft.md) and [VectorCraft](vectorcraft.md).

- App page: https://getartcraft.com/apps/filmcraft
- Source: https://github.com/storytold/filmcraft
- Checked with version 0.21.1 (alpha).

Origin: 2026-12-29, asked to set up the video editor next to the other two ArtCraft apps; installed the same way.

## Install

Turn on `filmcraft` in `profile` and run `./apply.sh`, or run `bash scripts/filmcraft.sh`. The script works like the PhotoCraft one: a system-wide Flatpak (`ai.storyteller.filmcraft`) from ArtCraft's own repo, a tightened sandbox, and a `~/.local/bin/filmcraft-cli` command.

## Folder access

FilmCraft asks for the whole home folder and all external drives by default. The script replaces that with **the Videos folder only**.

FilmCraft asks for so much because a project stores the full path of its footage. File > Open hands over only the file you pick, not the footage next to it. So, unlike in PhotoCraft, picking a project by hand is not enough:

- Keep projects and footage in `~/Videos`, or allow the folder they are in.
- Footage in a folder that isn't allowed shows as offline.
- An external drive has to be allowed too, by its full path, e.g. `/run/media/$USER/drive-name`.

The commands and rules are in [photocraft.md, "Folder access (Flatpak)"](photocraft.md#folder-access-flatpak). Use `ai.storyteller.filmcraft` as the app name.

## Commands

```bash
filmcraft-cli probe clip.mp4                                   # media info as JSON
filmcraft-cli --project cut.fcproj export out.mp4              # export the active sequence
filmcraft-cli export --list-presets                            # export presets
filmcraft-cli commands                                         # every editing command
filmcraft-cli mcp                                              # MCP server for AI agents
```

`filmcraft-cli mcp` has no read and write roots like the other two apps. The Flatpak permission is the only fence: an agent can read and overwrite anything in the allowed folders, including original footage.

## Transcribing speech

FilmCraft 0.21.1 has transcribe commands, but this Flatpak was built without Whisper, so they are refused ("speech-to-text is not available in this build"). `transcript.models` and `transcript.downloadModel` still work, which is misleading: the model it downloads can't be used.

Use Whisper itself instead: turn on `whisper` in `profile`, or run `bash scripts/whisper.sh`. It installs `whisper-cli` and one speech model, and runs on this computer. The script's header has an example. FilmCraft can take a finished transcript with its `transcript.set` command.

Origin: 2026-12-29, asked to set up Whisper through this project.

## Limitations

From the upstream README, not tested here:

- **Premiere projects (`.prproj`) can't be opened.** Bring a timeline over as FCP 7 XML, AAF or OTIO.
- **H.265 export needs an NVIDIA GPU**, and there is no AV1 export. H.264 works everywhere.
- **Colour grading and export run on the CPU**, so large footage is slow.
- Camera and phone files are less tested, and Linux gets less testing than macOS.

## Testing

### Install and sandbox

**Intent:** FilmCraft installs unattended and can only reach the Videos folder and folders that were allowed on purpose.

**Surfaces:**
- `scripts/filmcraft.sh`
- `~/.local/bin/filmcraft-cli`

#### Scenarios

- [ ] The app installs system-wide from ArtCraft's repo.
- [ ] A second run changes nothing and reports "already installed".
- [x] With the script's sandbox settings, Videos is writable; the rest of the home folder and running commands outside the sandbox are blocked (checked 2026-12-29 with a temporary install).
- [x] `filmcraft-cli` can't open a file in a folder that isn't allowed, and can after it is allowed (checked 2026-12-29 with a temporary install).
- [ ] If another `filmcraft-cli` already exists in `~/.local/bin`, the script stops and leaves it alone.

### Whisper

**Intent:** Speech can be transcribed on this computer after an unattended setup.

**Surfaces:**
- `scripts/whisper.sh`

#### Scenarios

- [x] Whisper and its speech model install without questions, and the model matches its checksum (checked 2026-12-29).
- [x] A second run changes nothing and reports "already installed" (checked 2026-12-29).

### Editing

**Intent:** Know that it works on this hardware before using it on real work.

**Surfaces:**
- FilmCraft app
- `filmcraft-cli export`

#### Scenarios

- [x] The app starts and finds hardware decoding (checked 2026-12-29 with a temporary install, Intel GPU).
- [x] The built-in demo exports to H.264 MP4 with sound (checked 2026-12-29 with a temporary install).
- [ ] A project in Videos reopens with its footage online.
- [ ] Real camera and phone footage plays and exports correctly.
