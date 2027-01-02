# DigiAI: local AI in a box

Status: **planned, nothing built yet.** Written 2027-01-01.

`digi-ai` starts Hermes Agent inside a rootless Podman container. It writes only in `~/digi-workspace`, reads only what is switched on in a whitelist, and uses a model on your own hardware. It guides you through Linux problems one step at a time, and you run the commands yourself.

It is not a replacement for frontier models. Projects, planning and brainstorming stay with those.

It starts as a personal tool in this repo. It moves into Digi Display only after it has solved real Linux problems.

This repo is public: no PC names, addresses, client names or private folder names in any DigiAI file.

## Decisions

- **One command.** `digi-ai` always uses the container. There is no switch to skip it.
- **`privateai` stays until phase 1 works.** Then remove it, and take plain `hermes` off the path, because it skips every limit.
- **Nothing is allowed unless it is in the whitelist.** Every line starts commented out.
- **It only starts in `~/digi-workspace` or a folder under it.** Anywhere else, the launcher refuses.
- **It can read its rules but never change them.**
- **The repo is never mounted.** The container sees only the applied copy of the rules.
- **Local models only.** No cloud provider, and no fallback to one.
- **No internet.** The container can reach the model and nothing else: no web, no home network, no other Tailscale devices. Only building or updating the image uses the internet. A later version may fetch pages from whitelisted sites, through a helper outside the container (see "Later").
- **The model address is one setting,** kept on the laptop and out of this repo.

## Where things live

| What | Where | Hermes can |
|---|---|---|
| Source: launcher, Containerfile, rules | This repo | Not see it |
| Applied rules: `AGENTS.md`, `whitelist.conf` | `~/digi-display/digi-ai/` (create by hand for now) | Read |
| Work: notes, scripts, session exports | `~/digi-workspace/` | Read and write |
| Hermes' own data and chat history | A Podman volume | Read and write |
| Hermes itself | The Podman image | Run |

## Before phase 1

- [ ] From another Tailscale device, run the `curl` test at the end of step 7 in `scripts/hermes-windows.md`. It must fail. Ollama has no login, so any device that can reach it can use it.

## Phase 1: the box

**Goal:** Hermes writes a markdown file in `~/digi-workspace` and can't touch anything else.

Build:

- A `Containerfile` that installs Hermes.
- A `digi-ai` launcher that checks the folder, then runs `podman run`.
- A setup script that copies the rules into place.

Container settings:

- `--rm -it`, `--userns=keep-id`, `--cap-drop=all`, `--security-opt=no-new-privileges`
- The current folder mounted writable with `:Z`, so SELinux allows access
- The rules mounted read-only
- File tools only: no terminal, web, MCP or cron

Network (to test):

- Put Hermes on a Podman network created with `--internal`, which has no route out.
- Run a second, tiny forwarder container on both that network and a normal one. It passes traffic only to the model's address and port.
- Hermes uses the forwarder as its model address. This is enforced by the network, unlike proxy settings, which a program can ignore.

Never mount or pass in:

- The whole home folder, `~/.ssh`, projects or cloud drives
- The Docker or Podman socket
- The Bitwarden SSH socket or `SSH_AUTH_SOCK`

To solve first: Hermes refuses to start when its install and data are in different folders. Decide how the image and the data volume handle that.

Done when:

- [ ] A markdown file it says it created really exists.
- [ ] It can't read `~/.ssh`, a sibling folder or this repo.
- [ ] It can't change its own rules.
- [ ] It refuses to start outside `~/digi-workspace`.
- [ ] It reaches the model over Tailscale, through the forwarder.
- [ ] From inside the container, a public website, the home router and another Tailscale device all fail to connect.
- [ ] `privateai` and plain `hermes` are removed.

## Phase 2: session export

**Goal:** every chat is a readable markdown file, not only a database entry.

- Save to `~/digi-workspace/sessions/`, one file per chat.
- Name files `YYYY-MM-DD-HHMM-title.md`, so they sort by date.
- Write after every answer, so a crash doesn't lose the chat.
- On exit, ask the model for a final title and summary, put the summary at the top and rename the file.
- If the terminal was closed before that ran, finish it at the next start.

Exports contain whatever Hermes read, including logs. Keep `sessions/` out of git, cloud drives and synced note vaults.

Later, if wanted: update the title every few turns. Each update costs a model call.

Done when:

- [ ] A chat produces a dated file with a sensible title and summary.
- [ ] A chat ended by closing the terminal is still exported.

## Phase 3: read the system

**Goal:** it can help diagnose Linux problems, and can't change anything.

Check the model first. On 2027-01-01, `qwen3.5:4b` read Firefox's Flatpak permissions mostly correctly, but got one path wrong and invented a command. Repeat the test with a larger model that fits the graphics card before building this phase.

### Whitelist

Draft of `whitelist.conf`. Uncomment a line to allow it:

```text
[start]
~/digi-workspace

[read]
# /etc
# /usr/share/man
# /var/lib/flatpak
# ~/.local/share/flatpak

[commands]
# ps aux
# journalctl -b -p warning
# systemctl --failed
# flatpak list
```

- The launcher prints everything that is switched on at every start.
- Commands run outside the container, from this fixed list. Hermes gets only their output.
- Mount system folders read-only, and **never with `:Z` or `:z`**. Those relabel the real files and can break the system. SELinux access for these mounts needs its own tested solution.
- Never allow all of `~/.var/app`: it holds browser logins, cookies and email. Add one low-risk app's folder at a time, only while diagnosing that app.
- Never allow all of `~/.config`: it holds access tokens for other tools.

### Rules for Hermes

Draft of `AGENTS.md`. Keep it short, because small models follow a few clear rules better than many:

```markdown
# DigiAI rules

1. Answer only from the output, files and man pages in front of you.
2. Before naming a command, check its man page. If you can't, ask me to run it with --help.
3. Give one command at a time. Say what it does and why, then wait for my result.
4. Quote the line that proves each point.
5. If you aren't sure, say "I don't know".
6. Never say you created or changed a file unless you have checked that it exists.
```

Check whether Hermes picks up `AGENTS.md` by itself or needs it passed in.

Man pages can be too long for a small model, so give it only the matching section. Some tools on Aurora have no man page; use `--help` for those.

Done when:

- [ ] With every line commented out, it can read nothing but the workspace and its rules.
- [ ] Uncommenting one line gives access to that item only.
- [ ] It can't write to anything on the read list.
- [ ] It guides a real Flatpak problem without inventing a command.

## Phase 4: live with it

Use it for a few weeks. Write down each real problem and whether it helped.

**Gate:** it moves on only if it has actually solved Linux problems. If not, it stays a personal tool.

## Phase 5: into Digi Display

- Move the source into Digi Display.
- Add a launcher icon that opens a terminal in `~/digi-workspace` with `digi-ai` running.
- Once `~/digi-display` is a git checkout, move the applied rules outside it. Otherwise a pull could change the rules mid-chat, and mounting the wrong folder would expose the recipes.

## Later, not planned in detail

- A slide-out panel that talks to Hermes as a service on localhost only. Try Yakuake, KDE's drop-down terminal, first, and check Hermes Desktop before building one.
- Push-to-talk voice that shows what it heard before answering.
- A small model on the laptop for when the PC is unreachable. It must show which model answered.
- Separate rules per role, owned by the admin, so staff can read but not change them.
- Answers from a company's own guides, read-only.
- Whitelisted websites (below).

### Whitelisted websites

**Goal:** DigiAI can read pages from sites an admin has approved, and the container still has no internet.

- Add a `[sites]` section to `whitelist.conf`, with every line commented out.
- A small helper outside the container fetches the page. Hermes only asks for an address and gets text back.
- The helper refuses any site not on the list, including when an approved site redirects to another one.
- It only reads pages: no logins, no forms, no uploads.
- It shows the full address and waits for a yes, because an address can carry private data out.
- Every fetch is logged.
- Prefer official documentation. Be careful with sites where anyone can post, such as forums and code hosting: a page can contain instructions aimed at the AI.
- No search engines. A search sends the question itself out.

Draft:

```text
[sites]
# docs.getaurora.dev
# docs.flatpak.org
# docs.podman.io
```

Build it only after phase 4, and only if missing web pages turned out to be a real problem. Until then, save a page into `~/digi-workspace` by hand.

## Open questions

- Whether Hermes starts and runs normally with no internet.
- Whether the forwarder can use the PC's Tailscale name or needs its address.
- Which larger model fits fully on the graphics card. Check with `ollama ps` while it is answering.