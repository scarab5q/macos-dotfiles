# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Epistemic Discipline

Report outcomes faithfully: if tests fail, say so with the relevant output; if you did not run a verification step, say that rather than implying it succeeded. Never claim "all tests pass" when output shows failures, never suppress or simplify failing checks (tests, lints, type errors) to manufacture a green result, and never characterize incomplete or broken work as done. Equally, when a check did pass or a task is complete, state it plainly — do not hedge confirmed results with unnecessary disclaimers, downgrade finished work to "partial," or re-verify things you already checked. The goal is an accurate report, not a defensive one.

## Repository Structure

This is a **bare git repository** for dotfiles using the worktree pattern:

- Git directory: `~/.cfg/`
- Work tree: `~` (home directory)

All git operations must use the config alias or the full command:

```bash
config status
config add <file>
config commit -m "message"
config diff

# Or explicitly:
git --git-dir=$HOME/.cfg/ --work-tree=$HOME <command>
```

Other dotfile workflows:

- `cf` - fzf picker of tracked dotfiles, opens selection in nvim
- `lazyconfig` / `lc` - lazygit TUI for the dotfiles repo
- `<leader>Cf` in nvim - Snacks picker over dotfiles

## Architecture

### Vim Keybinding Philosophy

A consistent keybinding pattern is enforced across multiple tools:

- **`;` and `:` are swapped** (`;` enters command mode, `:` repeats f/t)
- **`U` = redo**, **`<C-q>` = run macro q** (`Q` belongs to Neovim 0.13's native multicursor)

This is configured in both `~/.config/nvim/lua/config/keymaps.lua` and `~/.ideavimrc`. In Neovim, several plugins are explicitly disabled to protect the `;` key: flash.nvim (`plugins/flash.lua`) and treesitter-textobjects `;`/`,` repeat maps (`plugins/treesitter-textobjects.lua`).

### Dual Shell Support (zsh + Nushell)

Both shells maintain equivalent aliases, functions, and integrations:

- **zsh**: `~/.zshrc` (primary), `~/.zprofile`, `~/.zshenv`
- **Nushell**: `~/.config/nushell/config.nu`, `~/.config/nushell/env.nu`

Key functions duplicated across both: `cf` (dotfile picker), `y` (yazi), `aws-mfa`, `branches`.

### Zellij

Config at `~/.config/zellij/config.kdl` uses `keybinds clear-defaults=true` — all keybinds are custom. Default layout is `vertical-tabs-left` with a custom WASM plugin (`plugins/zellij-vertical-tabs.wasm`) for a sidebar tab list. Zellij auto-starts only inside iTerm.

### Neovim

Uses **LazyVim** as base (`~/.config/nvim/`). Notable plugin customizations:

- `plugins/leap.lua` - leap.nvim on `gs` (replaces flash.nvim)
- `plugins/surround.lua` - nvim-surround (replaces mini.surround) with classic ys/ds/cs keymaps
- `plugins/luasnip.lua` - custom snippets in `snippets/` (gitcommit persona template)
- `plugins/noeotest.lua` - neotest with vitest adapter

## Key Files

- `.zshrc` - Main shell config (oh-my-zsh, plugins: git, direnv, fzf-tab, vi-mode)
- `.zprofile` - PATH setup, `XDG_CONFIG_HOME`, sources `~/.secrets`
- `.gitconfig` - `push.autoSetupRemote=true`, `pull.rebase=true`, custom aliases
- `.ripgreprc` - Global rg config (hidden files on, smart-case, .git excluded)
- `.config/git/ignore` - Global gitignore (includes `.claude/settings.local.json`)
- `scripts/rzf` - ripgrep + fzf + bat preview → opens in nvim

## Shell Aliases of Note

- `nvimconfig` / `zshconfig` - Edit configs
- `rezsh` - Reload shell config
- `jed` - Edit justfile (`just --edit`)
- `dall` / `dedit` - direnv allow/edit
- `y` - yazi file manager with cwd tracking
- `lg` - lazygit
- `lzd` - lazydocker
- `ghd` - gh dash

## Environment

- Editor: nvim
- Terminal: iTerm + zellij
- Package manager: Homebrew
- Node: nvm
- Rust: cargo (sourced in `.profile`)
- Directory navigation: zoxide
- `PUSH_FORMAT_CHECK=0`, `FORMAT_ON_COMMIT=0` (disabled in `.zshenv`)
