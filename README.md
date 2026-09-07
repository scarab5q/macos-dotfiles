# macos-dotfiles

Shell, editor and tool configuration for a Mac, kept as a **bare git repository** whose work
tree is the home directory. There are no symlinks and no install-time copying: the files in this
repo *are* the files in `~`.

```
~/.cfg          the git directory (bare)
~               the work tree
config …        alias for: git --git-dir=$HOME/.cfg --work-tree=$HOME …
```

Everything in `~` is ignored by default; only the paths whitelisted in [`.gitignore`](.gitignore)
are tracked. That is what keeps logs, caches, secrets and work-specific files out of a public repo.

## Install

New machine or one that already has its own configs, the command is the same:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/scarab5q/macos-dotfiles/main/scripts/dotfiles-install.sh)
```

[`scripts/dotfiles-install.sh`](scripts/dotfiles-install.sh) is idempotent and does, in order:

| Step | What | Skip with |
| --- | --- | --- |
| 1 | Clone `~/.cfg` and check the files out into `~`. Existing files that differ are moved to `~/.cfg-backup/<timestamp>/`, never overwritten. | never |
| 2 | Homebrew if missing, then `brew bundle` over [`Brewfile`](Brewfile) | `--skip-brew` |
| 3 | Install the gitleaks pre-commit hook into `~/.cfg/hooks` | never |
| 4 | oh-my-zsh plus the `fzf-tab` and `zsh-vi-mode` plugins the `.zshrc` expects | `--skip-zsh` |
| 5 | Clone nushell's `nu_scripts` for the completions `config.nu` sources | `--skip-nu` |
| 6 | Rust, then Helix built from the Steel plugin branch, then Steel | `--skip-helix` |
| 7 | Doom Emacs on the emacs-plus build from the Brewfile | `--skip-emacs` |
| 8 | `mise use --global node@24 pnpm@11 doppler@latest` | `--skip-mise` |

It ends by printing the steps it cannot do for you: creating a Secretive key and pointing
`.gitconfig` and `.jjconfig.toml` at it, writing `~/.secrets`, installing herdr, and adding your
own espanso matches. Re-run the script after `config pull` to pick up new tools.

On a machine that already has a config for one of these tools, look in `~/.cfg-backup/` after the
run and merge back whatever you want to keep.

## Daily use

```sh
config status                 # only tracked files; untracked ones are hidden on purpose
config diff
config add .zshrc             # a tracked file
config add -f ~/.config/x.toml  # a NEW file: it is ignored until forced once, or whitelisted
config commit -m "…"
config push
```

Two guards sit in front of every commit:

- **The whitelist.** `.gitignore` starts with `*`. A new file needs either an entry there (plus
  its parent directories, git un-ignores one level at a time) or a one-off `config add -f`.
  This is deliberate: `config add -A` can never sweep in a log, a cache or a snapshot.
- **gitleaks.** `~/.cfg/hooks/pre-commit` runs `gitleaks git --pre-commit --staged` and refuses the
  commit if anything in the staged diff looks like a credential. The hook file lives at
  [`scripts/dotfiles/pre-commit`](scripts/dotfiles/pre-commit); hooks themselves are not tracked
  by git, which is why the installer copies it into place.

Secrets never go in the repo. `.zshrc` runs `op inject` over `~/.secrets`, a file of
`export NAME=op://Vault/Item/field` lines resolved from 1Password at shell start, and
`.gitignore` refuses that file even when forced.

## What is here

| Path | Tool |
| --- | --- |
| `.zshrc`, `.zprofile` | zsh (login shell): oh-my-zsh, starship, zoxide, direnv, fzf-tab, vi-mode |
| `.config/nushell/` | nushell: same aliases and helpers as zsh, plus `pg.nu` (psql as tables) |
| `.config/nvim/` | Neovim on LazyVim, with two local plugins (`claude-yank.nvim`, `jj-stack.nvim`) |
| `.doom.d/` | Doom Emacs configuration |
| `.config/helix/` | Helix with the Steel plugin system: `config.toml`, `languages.toml`, `init.scm`, `helix.scm`, `req.scm` |
| `.config/zellij/` | zellij with custom wasm plugins (vertical tabs, autolock, navigator) |
| `.config/wezterm/` | wezterm |
| `.config/broot/`, `.config/lnav/` | file browser, log viewer |
| `.config/jj/`, `.jjconfig.toml` | jj with SSH signing through Secretive |
| `.gitconfig`, `.ripgreprc` | git (signing, delta) and ripgrep defaults |
| `.config/herdr/config.toml` | herdr; its logs, sessions and plugin clones stay local |
| `.config/espanso/config/default.yml` | espanso settings; match files stay local |
| `scripts/` | personal tooling: jj helpers (`jj-sync`, `jj-sweep`, `jj-autoclear`), `rzf`, raycast simulator clipboard scripts, the installer and hook |

The keybinding conventions shared across Neovim, Helix and Emacs: `;` and `:` are swapped, `U` is
redo, `Q` runs macro `q`.

## Helix with Steel

Upstream Helix has no plugin system yet. This config targets the one being built on the
`steel-event-system` branch of [mattwparas/helix](https://github.com/mattwparas/helix), scripted
in [Steel](https://github.com/mattwparas/steel), a Scheme. The installer:

1. clones that branch to `~/src/helix-steel` and runs `cargo install --path helix-term --locked`,
   which puts `hx` in `~/.cargo/bin`;
2. symlinks `~/.config/helix/runtime` to the checkout's `runtime/` so grammars, queries and
   themes match the build, then runs `hx --grammar fetch` and `hx --grammar build`;
3. installs `steel-interpreter`, `steel-language-server` and `steel-forge` from the Steel revision
   the branch's `Cargo.lock` pins, so `languages.toml`'s `steel` language server works for `.scm`.

`init.scm` runs at startup, `helix.scm` holds the commands it exposes, `req.scm` the requires.
Plugins go in `~/.config/helix/plugins/` (untracked; `plugin-starter.hx` is the template). To
update, `git -C ~/src/helix-steel pull` and re-run the installer; it rebuilds only when the
checkout's commit differs from the one `hx --version` reports.

## Doom Emacs

Emacs itself is the `emacs-plus-app` cask from the `d12frosted/emacs-plus` tap, currently GNU
Emacs 31 with the emacs-plus patches. It installs `/Applications/Emacs.app` and symlinks
`emacs` and `emacsclient` into `/opt/homebrew/bin`. Doom is cloned to `~/.emacs.d` and the
configuration it loads is `~/.doom.d` from this repo. The installer runs `doom install
--no-config --no-env` (the `--no-config` matters: without it Doom writes a template over
`~/.doom.d`) on first run and `doom sync` after that. Run `doom sync` yourself after editing
`init.el` or `packages.el`; `config.el` changes take effect on restart or `doom/reload`.

The config expects the `ghostel` terminal package (installed by `packages.el` from GitHub, with a
native module it downloads on first use) and Claude Code IDE integration; both degrade quietly if
their binaries are absent.

## Adding a machine-specific thing

Per-repo jj configs (`.config/jj/repos/<hash>/`), herdr plugin clones, espanso match files and
anything containing account identifiers stay out of the repo on purpose. If a tracked file needs a
value that differs per machine, read it from the environment and put the value in `~/.secrets`,
as `aws-1pass` does with `AWS_MFA_SERIAL`.
