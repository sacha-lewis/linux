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

## Testing

### Install source order

**Intent:** Apps come from the most maintained source available, and scripts run unattended.

**Surfaces:**
- `scripts/*.sh`

#### Scenarios

- [ ] An app Aurora provides (image or `ujust` recipe) is installed through Aurora's recipe, not copied install steps.
- [ ] A `ujust` recipe used by a script completes without prompting when run with no terminal input.
- [x] `ujust install-jetbrains-toolbox` runs without prompts (checked 2026-12-12 on a machine where Toolbox was already installed).
