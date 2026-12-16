# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Personal macOS dotfiles for bootstrapping a new machine. There is no application code: the "build" is `make`, which installs Homebrew, symlinks config files into `$HOME` with GNU Stow, and sets up zsh, mise (Node, Python, Ruby, Rust), AWS profiles and GPG keys. Everything is XDG Base Directory oriented (`~/.config`, `~/.local/share`, `~/.local/state`, `~/.cache`); nothing except `~/.zshenv` is meant to live directly in `$HOME`.

## Commands

```zsh
make                 # full install (the `all` target); prompts for sudo, AWS keys and a GPG backup path
make macos           # apply macOS `defaults` from macos.sh (separate from `all`, needs a restart afterwards)
make test-all        # CI assertions: symlinks exist, mise tools and gems installed, AWS credentials file, GNUPGHOME perms
make test-stow       # just check the Stow symlinks
make stow            # re-link dot-files/ into $HOME after adding/renaming a config file
make brew-formulae   # brew bundle --file=homebrew/Brewfile
make brew-casks      # brew bundle --file=homebrew/Caskfile (skipped in CI)
```

Individual targets (`mise`, `duti`, `gpg-keys`, `aws-credentials-legado`, ...) can be run alone. The Makefile uses `SHELL:=/bin/zsh` and relies on `XDG_*`, `ZDOTDIR` and `GNUPGHOME` already being exported, so run it from a shell that has sourced `dot-files/dot-zshenv` (CI copies it to `~/.zshenv` first; `make xdg_specs` does the same).

CI (`.github/workflows/github-actions.yml`) runs `make` then `make test-all` on `macos-latest` on every push. Targets check `ifndef CI` to skip interactive or already-done steps (sudo keep-alive, Homebrew install, casks, GPG import). When adding a target that prompts or needs a GUI, guard it the same way and add a matching `test-*` assertion.

## Layout and how the pieces connect

- `dot-files/` is the single Stow package. Stow is run with `--dotfiles`, so `dot-zshenv` becomes `~/.zshenv` and `dot-config/` becomes `~/.config/`. Files below `dot-config/` keep their literal names (`.zshrc`, `.zlogin` are already dotted). `--no-folding` means every file is linked individually and `--adopt` pulls pre-existing files in `$HOME` back into the repo, which will show up as a diff. When you add a config file here, also add a `test -L` line to `test-stow`.
- `dot-files/dot-zshenv` is the root of the whole setup. It exports the XDG dirs and relocates every tool (AWS, Bundler, GnuPG, npm, irb, zsh history) into them; mise needs no variables because it honours the XDG dirs by default, and it installs Rust into the `CARGO_HOME` / `RUSTUP_HOME` set here. It is copied, not stowed, by `make xdg_specs` because `ZDOTDIR` must be set before Stow runs; `make stow` then replaces the copy with a symlink.
- Zsh loads from `$ZDOTDIR` (`~/.config/zsh`): `.zshrc` is the Oh My Zsh config (plugins list, theme `robbyrussell-custom`), `.zlogin` holds aliases, the `gsweep` function and PATH additions (`./bin`). The Oh My Zsh `mise` plugin in `.zshrc` runs `mise activate zsh`; it must stay after `brew` in `plugins=(...)`, because the `brew` plugin is what puts `/opt/homebrew/bin` on PATH and the `mise` plugin returns silently if `mise` is not found. Oh My Zsh itself is installed into `$ZDOTDIR/ohmyzsh`; `ohmyzsh-custom/` is a second Stow package targeted at `$ZDOTDIR/ohmyzsh/custom` (currently only the prompt theme).
- `dot-config/git/hooks/worktree-copy` is a global `post-checkout` hook registered in the git config with `hook.worktree-copy.*` (config-based hooks, Git 2.54+), so it runs alongside each repo's own `.git/hooks`. On `git worktree add` it copies the untracked files matching the main checkout's `.worktreeinclude` (gitignore syntax, the same file Claude Code reads for its own worktrees; globally ignored in `dot-config/git/ignore`) into the new worktree; repos without that file are untouched. Keep it exiting 0: a post-checkout hook's status becomes the checkout's exit status.
- `dot-files/dot-claude/` holds the user-level Claude Code files stowed into `~/.claude`: `CLAUDE.md` (always-on personal defaults for every project; keep it under ~200 lines), `rules/*.md` (language-specific defaults, path-scoped with `paths:` frontmatter so they load only when matching files are touched), `skills/` (user-level skills I wrote, currently `dependency-updates`, my update method) and `settings.json` (permissions, model, hooks, plugins). A project's own CLAUDE.md, rules and skills win over these defaults. `~/.claude/skills/` also holds skills installed by tools and by `gh skill install` (LegalNature CLIs, `synced/`, and `gh-stack`, which `make gh-tools` installs from github/gh-stack together with the `gh stack` extension and `gh skill update` refreshes); those stay untracked, and `--no-folding` is what lets stowed files sit beside them. Auto memory (`~/.claude/projects/*/memory`) is per repository and machine-local by design: a preference that applies everywhere belongs in these tracked files, not in a memory. `settings.json` also sets `DISABLE_AUTOUPDATER=1`: Claude Code is installed by mise, and a tool's own updater must not touch a mise-managed install. The `claude` entry in the mise config has `auto_update = true`, so mise upgrades it itself (background, at a prompt, once a day); `mise upgrade claude` forces it. Only those are tracked; the rest of `~/.claude` (sessions, caches, history) stays local. Claude Code writes to `settings.json` itself (`/config`, plugin toggles), and because it is a symlink those writes land in the repo and show up as a diff to review. iTerm2's Claude Code integration writes there too: it appends a paragraph to `CLAUDE.md` (open the page Claude is working on in the workgroup's Browser pane) with a matching `permissions.allow` rule, and rewrites `settings.json` with sorted keys, `" : "` separators and no final newline. Keep that paragraph's wording, since iTerm2 may look for it before adding it again. Before committing a rewritten `settings.json`, restore the usual two-space format and key order so the diff shows only real changes. The hooks point at `~/.config/iterm2/cc-status`, a symlink that iTerm2's Claude Code integration installs; it is not part of the dotfiles.
- `dot-local/bin/thor-merge` (stowed to `~/.local/bin`, not on `PATH`) is what `THOR_MERGE` points at. Thor up to 1.4, and the copy vendored in Bundler, runs `THOR_MERGE` as a single program name, so a value with arguments such as `code --wait --diff` fails silently there; keep it a path to one executable.
- `homebrew/Brewfile` (formulae and taps) and `homebrew/Caskfile` (GUI apps) are separate so CI can install formulae without casks.
- `.duti` maps file extensions to default apps. `com.microsoft.VSCode` is VS Code. `make duti` runs duti, then `set-default-apps.swift` for what duti can't do: dynamic types (extensions no installed app declares, duti error -50) and types another app holds for every role. On recent macOS each change waits for a confirmation dialog, so the script runs one type at a time and is skipped in CI. Check results with `NSWorkspace.urlForApplication(toOpen:)`; `duti -x` reads an older API and can disagree. `#` lines are comments (both tools skip them); `.ts` and `.mts` are also macOS video types, so mapping them to VS Code is a deliberate trade-off, noted there.
- `macos.sh` is a standalone `defaults write` script, grouped by System Settings pane.
- mise manages Node, Python, Ruby, Rust and Claude Code from `dot-config/mise/config.toml` (and `miserc.toml` for the few settings mise reads before loading config files, such as `ignored_config_paths`) (`node = "lts"`, `python = "3"`, `ruby = "4"`, `rust = "stable"`, `claude = "latest"`, resolved to the newest match at install time). Project `mise.toml`, `.tool-versions` and idiomatic files (`.nvmrc`, `.ruby-version`, ...) override it; the idiomatic ones are opt-in via `idiomatic_version_file_enable_tools`. The default gem list is a `postinstall` on the Ruby entry. The config is a stowed symlink, so `mise use -g` and `mise settings set` write into the repo and show up as a diff to review. A stray `~/.tool-versions` is read as a parent-dir config and overrides the global one; do not create it.

## Secret redaction filter (important)

`.gitattributes` applies a `gitignoreSecret` clean filter to every file. The filter is defined in `dot-files/dot-config/git/config`. When a line consists only of the comment `# gitignoreSecret`, the filter replaces the value on the **next** line (everything after the first `=` or `:`) with `[REDACTED]` at commit time, while the working tree keeps the real value. This is how `ngrok.yml` (auth token) and `aws/config` (account ids) are tracked.

- The marker is a full comment line above the value, never a trailing comment. INI files such as the AWS config do not support inline comments, so a trailing marker becomes part of the value and breaks the tool.
- Never remove a `# gitignoreSecret` line or copy the value below it elsewhere. To protect a new value, add the marker line directly above it. Do not put secrets in ordinary comments either; only the line after a marker is redacted.
- Only genuinely sensitive values are marked. Regions and SSO session names are not, so the config works on a fresh machine without editing.
- The filter only exists once the stowed git config is active. On a fresh checkout before `make stow`, committing would write real values into history. `git status` may also show these files as modified until the filter is configured; that is expected, not a real change.
- `git show HEAD:<file>` is the way to confirm what is actually committed.

## Conventions

- Commit messages follow `feat: ...` style; changes land via PRs to `main`.
- Shell scripts are zsh unless invoking a remote installer that requires bash. `shfmt` is in the Brewfile for formatting.
- User-specific values (name, GPG key id, hostname `jmschp-macbook`, AWS profile names `arqshoah`, `legado`, `legalnature-*`) are intentional and hardcoded; do not generalise them.
