# DigiAI: local AI in a box

Status: **planned, nothing built yet.** Written 2027-01-01. Checked the same day against Hermes 1.1.2 and with throwaway Podman containers. **The decisions are made.**

`digi-ai` starts Hermes Agent inside a rootless Podman container. It writes only in `~/digi-workspace`, reads only what is switched on in a whitelist, and uses a model on your own hardware. It guides you through Linux problems one step at a time. It can run only the commands on the whitelist; you run everything else yourself.

It is not a replacement for frontier models. Projects, planning and brainstorming stay with those.

It starts as a personal tool in this repo. It moves into Digi Display only after it has solved real Linux problems.

This repo is public: no PC names, addresses, client names or private folder names in any DigiAI file.

```text
Terminal in ~/digi-workspace
  -> digi-ai (launcher: checks the folder, starts the containers)
  -> Hermes container: current folder (write), rules (read only), no internet
  -> forwarder container: passes traffic to the model's address and port only
  -> Tailscale -> Ollama on the PC -> model

From phase 3:
  Hermes container -> socket file -> helper on the laptop -> listed commands and sites only
```

## Settled

Decided 2027-01-01.

1. **Web pages:** Hermes asks a helper directly. No approval per page, because the site is already whitelisted.
2. **Applied rules** live in `~/.config/digi-ai/` from day one. `~/.config` as a whole is never mounted or whitelisted.
3. **The rules are mounted read-only as Hermes' `SOUL.md`.** A rules file in the workspace, such as `AGENTS.md`, may add instructions to that chat. This is accepted: it can't change the mounts, tools, network or whitelist. The launcher doesn't check for it.
4. **Whitelisted commands** can be run at any time during a chat, through the same helper.
5. **Chats are exported** to markdown on a clean exit only.
6. **Old `privateai` chats** are test data. They are deleted, not exported.

## Decisions

- **One command.** `digi-ai` always uses the container. There is no switch to skip it.
- **`privateai` stays until phase 1 works.** Then remove it, and take plain `hermes` off the path, because it skips every limit.
- **Nothing else is readable unless it is in the whitelist.** Every line starts commented out.
- **It only starts in `~/digi-workspace` or a folder under it.** Anywhere else, the launcher refuses. This is fixed in the launcher, not a whitelist setting.
- **Only the current folder is visible.** Started in `~/digi-workspace` itself, that is everything in it, exported chats included.
- **It can read its rules but never change them.** The same goes for its settings and its list of tools.
- **The repo is never mounted.** The container sees only the applied copy of the rules.
- **Local models only.** No cloud provider, and no fallback to one.
- **No internet.** The container can reach the model and nothing else: no web, no home network, no other Tailscale devices. Only building or updating the image uses the internet. **Approved websites** come with the whitelist in phase 3, one page at a time, fetched by the helper outside the container. The container itself stays offline.
- **The model address is one setting,** kept on the laptop and out of this repo.

## Where things live

| What | Where | Hermes can |
|---|---|---|
| Source: setup script, launcher, Containerfile, rules | `scripts/digi-ai.sh` and `scripts/digi-ai/` | Not see it |
| Applied rules, `whitelist.conf` and the model address | `~/.config/digi-ai/` | Read the rules only |
| Work: notes, scripts, session exports | `~/digi-workspace/` | Read and write |
| Hermes' own data and chat history | A Podman volume | Not through its file tools |
| Hermes itself | The Podman image | Run |
| The helper's log (phase 3) | On the laptop, outside the workspace | Not see it |

## What was tested

Checked 2027-01-01 on the laptop, in throwaway containers.

| Question | Result |
|---|---|
| Can the container write in the mounted folder, as your user? | Yes, files belong to you |
| Can it change a read-only mount, or see `~/.ssh` or projects? | No |
| On an internal network, can it reach the model through a forwarder? | Yes, it gave a full answer. **The name matters:** Ollama refuses most made-up names (error 403). `model.internal` works |
| Can it reach anything else? | No. A public website, the home router, another Tailscale device, the laptop's own web port and the PC directly all failed. |
| Can it look up internet names (DNS)? | No |
| Can Hermes' program and data be in different folders? | Yes, Hermes' own image does it: program in `/opt/hermes`, data in `/opt/data` |
| Can Hermes export chats to markdown? | Yes, built in: `hermes sessions export --format md` |
| Can the container read system folders? | `/usr/share/man` opens. SELinux blocks the Flatpak folders and some files in `/etc`; they open with `--security-opt label=disable` |
| Does `qwen3.5:4b` fit the graphics card? | Yes, fully: 4.5 GB with the 64K context |

Not tested yet: Hermes itself running in a container with these settings.

## Before phase 1

- [ ] From another Tailscale device, run the `curl` test at the end of step 7 in `scripts/hermes-windows.md`. It must fail. Ollama has no login, so any device that can reach it can use it.
- [ ] **The model is good enough.** Everything here depends on it. On 2027-01-01, `qwen3.5:4b` read Firefox's Flatpak permissions mostly correctly, but got one path wrong and invented a command. It has also claimed to create a file it hadn't. Repeat the test with a larger model that fits the graphics card, context included: `ollama ps` should show `100% GPU`. If no model that fits is good enough, stop here.

## Phase 1: the box

**Goal:** Hermes writes a markdown file in `~/digi-workspace` and can't touch anything else.

Build:

- **Image:** try Hermes' own image (`nousresearch/hermes-agent`, a fixed version) first. It normally starts as root and then switches user, which may clash with the settings below. If so, write a small `Containerfile` with program and data apart.
- **Launcher** `digi-ai`: refuses outside `~/digi-workspace` (after resolving links) or if a chat is already open, says so if the model can't be reached, then starts both containers and stops both at the end.
- **Setup script:** builds the image, installs the launcher, creates the folders and copies the rules. Safe to run twice, and never overwrites a whitelist you have edited.

Container settings:

- `--rm -it`, `--userns=keep-id`, `--cap-drop=all`, `--security-opt=no-new-privileges`
- The current folder mounted writable with `:Z`, so SELinux allows access
- The rules mounted read-only as Hermes' `SOUL.md`, and Hermes' settings read-only
- `HERMES_WRITE_SAFE_ROOT` set to the workspace, so file tools can't write to Hermes' own data
- `--toolsets file,clarify`: read, write, edit and search files, and ask you a question. No terminal, web, MCP or cron

Network (tested, see above):

- Put Hermes on a Podman network created with `--internal`, which has no route out.
- Run a second, tiny forwarder container on both that network and a normal one. It passes traffic only to the model's address and port.
- Name the forwarder `model.internal` and use that as Hermes' model address.
- The launcher looks up the PC's address and gives it to the forwarder, so Hermes never sees it.
- This is enforced by the network, unlike proxy settings, which a program can ignore.

Never mount or pass in:

- The whole home folder, all of `~/.config`, `~/.ssh`, projects or cloud drives
- The Docker or Podman socket (the helper's own socket in phase 3 is the only one allowed)
- The Bitwarden SSH socket or `SSH_AUTH_SOCK`
- API keys or other variables from your shell

### Rules for Hermes

Keep them short, because small models follow a few clear rules better than many:

```markdown
# DigiAI rules

1. Answer only from the output and files in front of you.
2. Before relying on a command or option, ask me to run it with --help, unless its help text is already here.
3. Give one command at a time. Say what it does and why, then wait for my result.
4. Quote the line that proves each point.
5. If you aren't sure, say "I don't know".
6. After writing a file, read it back. Never say you created or changed a file without doing that.
```

Done when:

- [ ] A markdown file it says it created really exists.
- [ ] It can't read `~/.ssh`, a sibling folder or this repo.
- [ ] It can't change its `SOUL.md`, settings or tools.
- [ ] It refuses to start outside `~/digi-workspace`, also through a link.
- [ ] Hermes starts and answers normally with no internet.
- [ ] It reaches the model over Tailscale, through the forwarder, and says so clearly when it can't.
- [ ] From inside the container, a public website, the home router and another Tailscale device all fail to connect.
- [ ] Running the setup script again changes nothing.
- [ ] `privateai`, plain `hermes` and `scripts/hermes-agent.sh` are removed, and `~/.hermes-private` is deleted with its test chats. The Windows guide stays.

## Phase 2: session export

**Goal:** every chat that ends normally is a readable markdown file, not only a database entry.

- Use Hermes' own markdown export, with its option to hide keys and tokens (`--redact`). It can miss things.
- Save to `~/digi-workspace/sessions/`, one file per chat.
- Export from a separate, short container after the chat, so the chat itself doesn't need access to old ones.
- Name files `YYYY-MM-DD-HHMM-title.md`, so they sort by date.
- Write on a clean exit only. A chat that ends any other way stays in Hermes' database.
- Before writing, ask the model for a final title and summary, put the summary at the top and rename the file. If the PC is unreachable, export without them.

Exports contain whatever Hermes read, including logs. Keep `sessions/` out of git, cloud drives and synced note vaults.

Later, if wanted: update the title every few turns. Each update costs a model call.

Done when:

- [ ] A chat produces a dated file with a sensible title and summary.
- [ ] Exporting twice doesn't create duplicates.

## Phase 3: whitelist, for the system and websites

**Goal:** it can help diagnose Linux problems using your system's files, command output and approved websites, and can't change anything.

Everything here is switched on in one file, `whitelist.conf`. Build the system part first, then websites.

### The helper

A small script that runs outside the container, as your user. It is how Hermes gets command output, help text and web pages.

- The launcher starts it with `digi-ai` and stops it at the end. It is not an always-on service.
- It is an MCP server with two tools: run a listed command, and fetch a page. These are the only tools phase 3 adds. Hermes still has no terminal.
- It is reached through a socket file mounted into the container, not a network port.
- It reads `whitelist.conf` itself. Hermes can't change the list.
- Commands run exactly as written in the file, without a shell. Hermes picks a line and can't add arguments or chain commands. A command that needs an app name therefore needs one line per app.
- `[help]` text is available on request in the same way.
- It limits how long a command runs and how much output it returns.
- It logs every request, including refused ones, outside the workspace.

### Whitelist

Draft of `whitelist.conf`. Uncomment a line to allow it:

```text
[read]
# /etc
# /var/lib/flatpak
# ~/.local/share/flatpak

[commands]
# ps -eo pid,user,comm
# journalctl -b -p warning
# systemctl --failed
# flatpak list
# flatpak info --show-permissions org.mozilla.firefox

[help]
# flatpak
# systemctl
# journalctl

[sites]
# docs.getaurora.dev
# docs.flatpak.org
# docs.podman.io
```

- The launcher prints everything that is switched on at every start.
- Commands run through the helper, any time during a chat. Hermes gets only their output.
- List only commands that read. The helper runs whatever is on the list and can't tell whether a line changes something.
- `ps aux` was replaced: it shows other programs' full command lines, which can contain passwords or tokens.
- `[help]` replaces reading `/usr/share/man`, where pages are stored compressed. The helper returns the listed command's man page, or its `--help` if it has none (such as `ujust`), as plain text. They can be too long for a small model, so the output limit applies.
- Mount system folders read-only, and **never with `:Z` or `:z`**. Those relabel the real files and can break the system.
- For folders SELinux blocks, `label=disable` works but removes one layer of protection from the whole container. Use it only when such a line is switched on. The folder, read-only and network limits still hold.
- The launcher refuses lines that expose too much, even if someone adds them: `/`, the home folder, `~/.ssh`, and the two below.
- Never allow all of `~/.var/app`: it holds browser logins, cookies and email. Add one low-risk app's folder at a time, only while diagnosing that app.
- Never allow all of `~/.config`: it holds access tokens for other tools.

Done when:

- [ ] With every line commented out, it can read nothing but the workspace and its rules.
- [ ] Uncommenting one line gives access to that item only.
- [ ] It can't write to anything on the read list.
- [ ] Running the same listed command twice in one chat gives fresh output.
- [ ] An unlisted command, an added argument and a chained command are refused.
- [ ] The helper stops when `digi-ai` closes.
- [ ] It guides a real Flatpak problem without inventing a command.

### Whitelisted websites

**Goal:** DigiAI can use pages from approved sites, and the container still has no internet.

- Sites come from `[sites]` in `whitelist.conf`. Each line is one exact site name.
- Hermes asks the helper for an address. There is no approval per page.
- The helper saves the page as plain text in `pages/` in the current folder, with its address and the date at the top.
- The helper chooses the file name, and refuses to save if `pages/` is a link, so a page can't be written outside the current folder.
- It refuses any site not on the list, including when an approved site redirects to another one. It compares the whole site name, so `docs.flatpak.org.example.com` doesn't pass, and accepts only `https`.
- It refuses names that lead to the home network, Tailscale or the laptop itself.
- It only reads pages: no logins, no forms, no uploads.
- It refuses addresses with a `?` part or that are unusually long, because an address can carry private data out.
- Prefer official documentation. Be careful with sites where anyone can post, such as forums and code hosting: a page can contain instructions aimed at the AI.
- No search engines. A search sends the question itself out.
- Long pages may not fit a small model, so Hermes should search them, not read them whole.
- When this is built, add a rule for Hermes: *"If you need a web page, fetch it from a site on the list. Never guess what a page says."* The launcher tells Hermes which sites are switched on.

Done when:

- [ ] With every line commented out, no page can be fetched.
- [ ] A page from an approved site is saved as readable text, and Hermes can quote it.
- [ ] A site not on the list, a lookalike name and a redirect to another site are all refused.
- [ ] An address that leads to the home network or Tailscale is refused.
- [ ] Every fetch is in the log, refused ones too.
- [ ] If `pages/` is a link to another folder, nothing is saved.
- [ ] The container still can't reach any website by itself.

## Phase 4: live with it

Use it for a few weeks. Write down each real problem and whether it helped.

**Gate:** it moves on only if it has actually solved Linux problems. If not, it stays a personal tool.

## Phase 5: into Digi Display

- Move the source into Digi Display.
- Add a launcher icon that opens a terminal in `~/digi-workspace` with `digi-ai` running.
- Keep the applied rules outside any git checkout. Otherwise a pull could change the rules mid-chat, and mounting the wrong folder would expose the recipes.

## Later, not planned in detail

- A slide-out panel that talks to Hermes as a service on localhost only. Try Yakuake, KDE's drop-down terminal, first, and check Hermes Desktop before building one.
- Push-to-talk voice that shows what it heard before answering.
- A small model on the laptop for when the PC is unreachable. It must show which model answered.
- Separate rules per role, owned by the admin, so staff can read but not change them.
- Answers from a company's own guides, read-only.
- Exporting chats that didn't end cleanly, at the next start.

## Limits

- **No undo in the workspace.** Hermes can overwrite or empty any file in the folder it starts in. Keep originals elsewhere.
- **Files and pages can carry instructions.** Text in a log, note or saved page may steer a small model. The box limits the damage, and the helper runs only what is on the whitelist. Anything else, you run yourself.
- **An address can leak a little.** Without approval per page, a tricked model could still put a little private text in an address on an approved site. The limits on addresses and the log reduce this but don't remove it.

## Open questions

Test before building phase 3:

- Can the container reach the helper's socket with SELinux on? Don't turn SELinux protection off just to make it work without asking first.
- Can Hermes use an MCP server over a socket file, or does it need a small bridge inside the container?

Other:

- Whether Hermes starts and runs normally with no internet. `privateai` already works with its web requests blocked, which is a good sign.
- Which larger model fits fully on the graphics card. Check with `ollama ps` while it is answering.

## Testing

The "Done when" lists are the test scenarios. They are checked by hand, and nothing is ticked until it has been run.
