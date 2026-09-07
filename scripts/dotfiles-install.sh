#!/usr/bin/env bash
# dotfiles-install.sh — set this dotfiles repo up on a Mac, new or already in use.
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/scarab5q/macos-dotfiles/main/scripts/dotfiles-install.sh)
#
# or, once the repo is checked out, simply `~/scripts/dotfiles-install.sh`.
#
# The repo is a bare git directory at ~/.cfg whose work tree is $HOME, driven by
# the `config` alias (defined in .zshrc, and as `cfg` below). Every step is
# idempotent: re-run the script after pulling to pick up new tools.
#
# Steps, each skippable with the flag in brackets:
#   1. clone/refresh ~/.cfg and check the files out into ~         (always)
#      files that already exist and differ are moved to ~/.cfg-backup/<stamp>/
#   2. Homebrew + `brew bundle` over ~/Brewfile                    [--skip-brew]
#   3. the gitleaks pre-commit hook for this repo                  (always)
#   4. oh-my-zsh and its two custom plugins                        [--skip-zsh]
#   5. nushell's nu_scripts completions clone                      [--skip-nu]
#   6. Rust toolchain, Helix from the Steel branch, Steel itself   [--skip-helix]
#   7. Doom Emacs on the emacs-plus build                          [--skip-emacs]
#   8. mise runtimes (node, pnpm, doppler)                         [--skip-mise]
#
# Nothing here needs sudo. Homebrew's own installer asks for your password.

set -euo pipefail

REPO_URL="${DOTFILES_REPO:-git@github.com:scarab5q/macos-dotfiles.git}"
BRANCH="${DOTFILES_BRANCH:-main}"
CFG_DIR="$HOME/.cfg"
BACKUP_DIR="$HOME/.cfg-backup/$(date +%Y%m%d-%H%M%S)"
HELIX_SRC="$HOME/src/helix-steel"

SKIP_BREW=0 SKIP_ZSH=0 SKIP_NU=0 SKIP_HELIX=0 SKIP_EMACS=0 SKIP_MISE=0
for arg in "$@"; do
  case "$arg" in
    --skip-brew) SKIP_BREW=1 ;;
    --skip-zsh) SKIP_ZSH=1 ;;
    --skip-nu) SKIP_NU=1 ;;
    --skip-helix) SKIP_HELIX=1 ;;
    --skip-emacs) SKIP_EMACS=1 ;;
    --skip-mise) SKIP_MISE=1 ;;
    -h | --help) sed -n '2,25p' "$0"; exit 0 ;;
    *) echo "unknown flag: $arg" >&2; exit 2 ;;
  esac
done

cfg() { git --git-dir="$CFG_DIR" --work-tree="$HOME" "$@"; }
step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------------------
step "1/8 dotfiles repo"
if [ ! -d "$CFG_DIR" ]; then
  git clone --bare "$REPO_URL" "$CFG_DIR"
fi
# A bare clone has no remote-tracking branches; give it the normal refspec so
# `config fetch` / `config pull` behave like any other checkout.
cfg config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
cfg fetch --quiet origin "$BRANCH"
# Without this every untracked file in ~ shows up in `config status`.
cfg config status.showUntrackedFiles no

# First checkout attempt. Git refuses to overwrite files that already exist and
# differ; move those aside and try again.
if ! cfg checkout "$BRANCH" 2>/tmp/cfg-checkout.err; then
  conflicts=$(sed -n 's/^\t//p' /tmp/cfg-checkout.err)
  if [ -z "$conflicts" ]; then
    cat /tmp/cfg-checkout.err >&2
    exit 1
  fi
  note "backing up files that would be overwritten to $BACKUP_DIR"
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    mkdir -p "$BACKUP_DIR/$(dirname "$f")"
    mv "$HOME/$f" "$BACKUP_DIR/$f"
    note "  $f"
  done <<<"$conflicts"
  cfg checkout "$BRANCH"
fi
cfg branch --set-upstream-to="origin/$BRANCH" "$BRANCH" >/dev/null 2>&1 || true
note "checked out $(cfg rev-parse --short HEAD) on $BRANCH"

# ---------------------------------------------------------------------------
step "2/8 Homebrew packages"
if [ "$SKIP_BREW" = 1 ]; then
  note "skipped"
else
  if ! have brew; then
    note "installing Homebrew"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
  fi
  brew bundle --file="$HOME/Brewfile" --no-upgrade
fi

# ---------------------------------------------------------------------------
step "3/8 gitleaks pre-commit hook"
mkdir -p "$CFG_DIR/hooks"
install -m 0755 "$HOME/scripts/dotfiles/pre-commit" "$CFG_DIR/hooks/pre-commit"
if have gitleaks; then
  note "installed; every commit to the dotfiles is scanned"
else
  note "hook installed but gitleaks is missing (brew install gitleaks) — commits will be refused until it is present"
fi

# ---------------------------------------------------------------------------
step "4/8 zsh"
if [ "$SKIP_ZSH" = 1 ]; then
  note "skipped"
else
  if [ ! -d "$HOME/.oh-my-zsh" ]; then
    # KEEP_ZSHRC: the tracked .zshrc is already in place; the installer must not replace it.
    RUNZSH=no KEEP_ZSHRC=yes CHSH=no \
      sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
  fi
  plugins="$HOME/.oh-my-zsh/custom/plugins"
  [ -d "$plugins/fzf-tab" ] || git clone --depth 1 https://github.com/Aloxaf/fzf-tab "$plugins/fzf-tab"
  [ -d "$plugins/zsh-vi-mode" ] || git clone --depth 1 https://github.com/jeffreytse/zsh-vi-mode "$plugins/zsh-vi-mode"
  note "oh-my-zsh + fzf-tab + zsh-vi-mode present"
fi

# ---------------------------------------------------------------------------
step "5/8 nushell"
if [ "$SKIP_NU" = 1 ]; then
  note "skipped"
else
  # config.nu sources git completions from the upstream nu_scripts repo, which is
  # deliberately not tracked here (it is a clone of someone else's repo).
  if [ ! -d "$HOME/.config/nushell/nu_scripts" ]; then
    git clone --depth 1 https://github.com/nushell/nu_scripts "$HOME/.config/nushell/nu_scripts"
  fi
  note "nu_scripts present; run \`nu\` to try the config"
fi

# ---------------------------------------------------------------------------
step "6/8 Helix with the Steel plugin system"
if [ "$SKIP_HELIX" = 1 ]; then
  note "skipped"
else
  if ! have cargo; then
    if have rustup-init; then rustup-init -y --no-modify-path; else
      curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
    fi
  fi
  # shellcheck disable=SC1091
  [ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

  # Upstream Helix has no plugin system yet; the Steel one lives on a branch of
  # mattwparas's fork. ~/.config/helix/{init,helix,req}.scm are written for it.
  if [ ! -d "$HELIX_SRC" ]; then
    git clone --branch steel-event-system https://github.com/mattwparas/helix.git "$HELIX_SRC"
  else
    git -C "$HELIX_SRC" pull --ff-only || note "helix-steel: local changes, not pulled"
  fi
  # `hx --version` prints the commit it was built from; rebuild when the checkout moved.
  if ! have hx || ! hx --version 2>/dev/null | grep -q "$(git -C "$HELIX_SRC" rev-parse --short=7 HEAD)"; then
    note "building hx from $HELIX_SRC (takes a few minutes)"
    (cd "$HELIX_SRC" && cargo install --path helix-term --locked)
  fi
  # Runtime (grammars, queries, themes) must match the build.
  if [ ! -e "$HOME/.config/helix/runtime" ]; then
    ln -s "$HELIX_SRC/runtime" "$HOME/.config/helix/runtime"
  fi
  hx --grammar fetch >/dev/null && hx --grammar build >/dev/null
  # Steel: the interpreter, its LSP (languages.toml points at it) and forge, the
  # plugin package manager. Pinned to the revision the Helix branch expects by
  # reading it from the branch's lockfile.
  steel_rev=$(grep -A3 'name = "steel-core"' "$HELIX_SRC/Cargo.lock" | sed -n 's/.*steel.git?[^#]*#\([0-9a-f]*\).*/\1/p' | head -1)
  for crate in steel-interpreter steel-language-server steel-forge; do
    if ! cargo install --list | grep -q "^$crate "; then
      cargo install --git https://github.com/mattwparas/steel.git ${steel_rev:+--rev "$steel_rev"} "$crate" --locked
    fi
  done
  note "hx $(hx --version | cut -d' ' -f2) with steel $(steel --version 2>/dev/null | head -1)"
fi

# ---------------------------------------------------------------------------
step "7/8 Doom Emacs"
if [ "$SKIP_EMACS" = 1 ]; then
  note "skipped"
else
  if ! have emacs; then
    note "emacs is not on PATH; emacs-plus-app from the Brewfile puts it at /opt/homebrew/bin/emacs"
  fi
  if [ ! -d "$HOME/.emacs.d" ]; then
    git clone --depth 1 https://github.com/doomemacs/doomemacs "$HOME/.emacs.d"
    # ~/.doom.d is already checked out from this repo, so --no-config keeps
    # Doom's installer from writing a template over it.
    "$HOME/.emacs.d/bin/doom" install --no-config --no-env
  else
    "$HOME/.emacs.d/bin/doom" sync
  fi
  note "doom ready; ~/.emacs.d/bin is on PATH via .zprofile"
fi

# ---------------------------------------------------------------------------
step "8/8 mise runtimes"
if [ "$SKIP_MISE" = 1 ]; then
  note "skipped"
elif have mise; then
  mise use --global node@24 pnpm@11 doppler@latest
else
  note "mise missing (brew install mise)"
fi

# ---------------------------------------------------------------------------
step "manual steps that this script cannot do for you"
cat <<'EOF'
    1. Secretive: open the app once, create a key, add its public key to GitHub.
       Then point git and jj at it — both files reference a per-machine path:
         .gitconfig      user.signingkey  = ~/Library/Containers/com.maxgoedjen.Secretive.SecretAgent/Data/PublicKeys/<id>.pub
         .jjconfig.toml  signing.key      = the same path
       Commits are refused until this is right (commit.gpgsign = true).
    2. ~/.secrets: not tracked. `load-secrets` in .zshrc runs `op inject` over it, so
       write one `export NAME=op://Vault/Item/field` line per secret, plus the plain
       `export AWS_MFA_SERIAL=arn:aws:iam::<account>:mfa/<device>` that aws-1pass reads.
       Sign in to the 1Password CLI once (`op signin`).
    3. herdr (terminal workspace manager, https://herdr.dev): install the binary into
       ~/.local/bin; ~/.config/herdr/config.toml is tracked, its plugins are not.
    4. espanso: ~/.config/espanso/match/ is intentionally untracked. Add your own.
    5. Open a new terminal (or `rezsh`) so PATH, starship and zoxide come up.
EOF
