# Everything the dotfiles configure or call. Apply with:
#
#   brew bundle --file=~/Brewfile
#
# scripts/dotfiles-install.sh runs this for you. Rust (for Helix + Steel), Doom
# Emacs, oh-my-zsh and mise-managed runtimes are handled by that script, not here.

tap "d12frosted/emacs-plus"

# Shells and prompt
brew "nushell"          # ~/.config/nushell; zsh stays the login shell
brew "starship"         # prompt for both shells
brew "zellij"           # ~/.config/zellij, custom wasm plugins included
brew "direnv"
brew "zoxide"
brew "fzf"              # also backs the fzf-tab zsh plugin

# Editors and their helpers
brew "neovim"           # ~/.config/nvim (LazyVim)
brew "ripgrep"          # ~/.ripgreprc; nvim, Doom and rzf all shell out to it
brew "fd"
brew "bat"
brew "eza"
brew "broot"            # ~/.config/broot
brew "lnav"             # ~/.config/lnav
brew "coreutils"
brew "cmake"            # native module builds during `doom sync`
cask "emacs-plus-app"   # GNU Emacs 31 with the emacs-plus patches; Doom runs on it

# Version control
brew "jj"               # ~/.jjconfig.toml, ~/.config/jj
brew "gh"
brew "git-delta"
brew "mergiraf"         # jj's structural merge tool
brew "gitleaks"         # pre-commit secret scan for this repo (scripts/dotfiles/pre-commit)
brew "git-filter-repo"
brew "lazygit"
brew "lazydocker"

# Runtimes and tooling
brew "mise"             # node, pnpm, doppler versions
brew "rustup"           # `rustup-init` is run by the installer if cargo is missing
brew "yazi"

# Apps
cask "espanso"          # ~/.config/espanso; match files stay local
cask "1password-cli"    # `op`, which fills ~/.secrets
cask "secretive"        # SSH keys in the Secure Enclave; git and jj sign with it
cask "raycast"          # scripts/raycast
cask "wezterm@nightly"  # ~/.config/wezterm
cask "font-jetbrains-mono-nerd-font"
cask "font-symbols-only-nerd-font"
