# Nushell Configuration
# 

use std/util "path add"
path add "~/.local/bin"
path add "~/repos/worktrees"

$env.config = {
    edit_mode: 'vi'
    buffer_editor: 'nvim'
    # buffer_editor: ["emacsclient", "-s", "light", "-t"]
    keybindings: ($env.config.keybindings | append [
    {
      name: clear_screen
      modifier: control
      keycode: char_y
      mode: [emacs vi_normal vi_insert]
      event: { send: ClearScreen }
    }
    {
      # Ctrl+O: open the current command line in buffer_editor. Vi mode
      # doesn't bind OpenEditor by default, so bind it across all modes.
      name: edit_in_buffer
      modifier: control
      keycode: char_o
      mode: [emacs vi_normal vi_insert]
      event: { send: OpenEditor }
    }
  ])
}

# ============================================================
# ALIASES
# ============================================================

# Config editing
def zshconfig [] {
    run-external $env.config.buffer_editor ($env.HOME | path join ".config/nvim")
}
def nuconfig [] {
    run-external $env.config.buffer_editor ($env.HOME | path join ".config/nushell/config.nu")
}
def nvimconfig [] {
    run-external $env.config.buffer_editor ($env.HOME | path join ".config/nvim")
}
def ohmyzsh [] {
    run-external $env.config.buffer_editor ($env.HOME | path join ".oh-my-zsh")
}

# Reload config
def renu [] { exec nu }

# Dotfiles management (bare git repo)
def --wrapped cfg [...args] { ^git $"--git-dir=($env.HOME)/.cfg" $"--work-tree=($env.HOME)" ...$args }
def --wrapped lzycfg [...args] { lazygit $"--git-dir=($env.HOME)/.cfg" $"--work-tree=($env.HOME)" ...$args }
alias lc = lzycfg

# Lazygit
alias lg = lazygit

# Update the Steel-fork Helix while preserving unrelated local changes.
def hx-update-steel [] {
    git -C ~/src/helix-steel restore steel-docs.md
    git -C ~/src/helix-steel pull --rebase --autostash
    cd ~/src/helix-steel
    cargo xtask steel
    git restore steel-docs.md
    hx --grammar fetch
    hx --grammar build
}

# Git branch switcher with fzf
def branches [] {
    let branch = (git branch
        | lines
        | where {|line| not ($line | str starts-with "*") }
        | str trim
        | fzf --height=20% --reverse --info=inline
        | str trim)
    if ($branch | is-not-empty) {
        git checkout $branch
    }
}

# Direnv
alias dall = direnv allow
alias dedit = direnv edit

# git / but
alias gist = git status
alias bust = but status
alias bu = but

# Docker
alias rd = bash ~/repos/arrow/scripts/start-docker.sh
alias rdb = bash ~/repos/arrow/scripts/start-docker.sh --build
def dockerstopall [] {
    let containers = docker ps -q | lines
    if ($containers | is-not-empty) {
        docker stop ...$containers
        docker rm ...$containers
    }
}
alias lzd = lazydocker

# GitHub
alias ghd = gh dash

# Just
alias jed = just --edit

# Zellij
alias zr = zellij run --

# Emacs
def ecl [...args] { emacsclient -a "" -c ...$args }

# ============================================================
# PORTED FROM ZSH (high-priority quick aliases / defs)
# ============================================================

# Simple aliases (no pipelines, no subcommand chaining — safe as aliases)
# alias ls = eza
alias j = just
alias handoff = ~/scripts/handoff.sh
alias ded = direnv edit
def checkai [] { ^$env.EDITOR /tmp/run.sh }
alias npm = sfw npm
alias pnpm = sfw pnpm

# mkdir + cd. `def --env` so the cd persists in the caller's scope.
def --env mcd [dir: string] {
    mkdir $dir
    cd $dir
}

# Make /tmp/run.sh executable and run it. Pipe semantics differ from zsh's
# `&&` — in nu, use `;` (continue on success; throws if first fails).
def runai [] {
    chmod +x /tmp/run.sh
    /tmp/run.sh
}

# iOS simulator clipboard sync (zsh had these as aliases with pipes;
# nu aliases can't contain pipes, so they must be defs).
def simcopy [] {
    pbpaste | xcrun simctl pbcopy booted
}
def simpaste [] {
    xcrun simctl pbpaste booted | pbcopy
}

# jj/just subcommand shortcuts. `just` is itself a wrapper in this config, so
# `def --wrapped ... ...$rest` forwards flags through correctly.
def --wrapped jjst [...rest] { jj st ...$rest }
def --wrapped jst [...rest] { jj st ...$rest }
def --wrapped jdev [...rest] { just dev ...$rest }

# ============================================================
# CUSTOM FUNCTIONS
# ============================================================

# Dotfiles picker with fzf (cf command)
def cf [] {
    # Single-quoted: inside $"..." nushell would run `(path)` as a subexpression
    let fmt = ($env.HOME + '/%(path)')
    let files = (git --git-dir=($env.HOME | path join ".cfg") --work-tree=$env.HOME ls-tree --full-tree -r --full-name HEAD --format $fmt
        | fzf -m --preview 'bat --color=always {}'
        | lines)
    if ($files | is-not-empty) {
        ^$env.EDITOR ...$files
    }
}

# Yazi file manager with cwd tracking
def --env y [...args] {
    let tmp = (mktemp -t "yazi-cwd.XXXXXX")
    yazi ...$args --cwd-file $tmp
    let cwd = open $tmp | str trim
    if ($cwd | is-not-empty) and $cwd != $env.PWD {
        cd $cwd
    }
    rm -f $tmp
}

# AWS MFA helper
def aws-mfa [
    --base-profile (-b): string = "default"  # AWS base profile
    --region (-r): string = "eu-west-2"      # AWS region
    --duration (-d): int = 43200             # Session duration in seconds
    --serial (-s): string = ""               # MFA serial ARN (auto-detected if not provided)
] {
    let mfa_serial = if ($serial | is-empty) {
        let detected = (
            aws iam list-mfa-devices --profile $base_profile --query 'MFADevices[0].SerialNumber' --output text
            | str trim
        )
        if ($detected | is-empty) or $detected == "None" {
            error make {msg: "No MFA device found; pass --serial <mfa-serial-arn>"}
        }
        $detected
    } else {
        $serial
    }

    let code = (input $"MFA code for ($mfa_serial): ")

    let result = (aws sts get-session-token
        --profile $base_profile
        --serial-number $mfa_serial
        --token-code $code
        --duration-seconds $duration
        | from json)

    $env.AWS_ACCESS_KEY_ID = $result.Credentials.AccessKeyId
    $env.AWS_SECRET_ACCESS_KEY = $result.Credentials.SecretAccessKey
    $env.AWS_SESSION_TOKEN = $result.Credentials.SessionToken
    $env.AWS_REGION = $region
    $env.AWS_DEFAULT_REGION = $region
    $env.AWS_MFA_SESSION_EXPIRATION = $result.Credentials.Expiration

    print $"AWS MFA session active \(expires: ($result.Credentials.Expiration)\)"
}

# ============================================================
# INTEGRATIONS
# ============================================================

# fnm removed — mise (configured below) handles all node version management,
# including .nvmrc / .node-version files in projects without a mise config.
# See ~/.config/mise/config.toml for the idiomatic-version-file opt-in.

# Starship prompt
mkdir ($nu.data-dir | path join "vendor/autoload")
starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")

# Zoxide (cd replacement)
source ~/.zoxide.nu

# mise: per-project tool versions. Refresh the activation script each launch
# (so it tracks the installed mise binary), source it, then prime PATH right
# away — `mise activate nu` only updates PATH via a pre-prompt hook, so without
# this priming `nu -c` invocations would not see mise's tools.
#
# `source` reads the file at parse time, before any line here runs. When
# several shells start together (Herdr restoring panes), one shell can parse
# the file while another is mid-rewrite, see it empty, and fail with
# "mise_hook not found". Write to a per-process temp file and rename it into
# place: the rename is atomic, so readers always see a whole file.
mkdir ~/.cache/mise
let mise_tmp = $"($env.HOME)/.cache/mise/init.nu.($nu.pid)"
^mise activate nu | str replace --all "str upcase" "str uppercase" | save -f $mise_tmp
mv -f $mise_tmp ~/.cache/mise/init.nu
source ~/.cache/mise/init.nu
mise_hook

# Cargo/Rust
source ~/.cargo/env.nu

# Direnv hook (runs on directory change)
$env.config.hooks.env_change.PWD = $env.config.hooks.env_change.PWD? | default []
$env.config.hooks.env_change.PWD ++= [
    {||
        if (which direnv | is-empty) { return }
        direnv export json | from json | default {} | load-env
        # Fix PATH if direnv modified it (becomes string, needs to be list)
        if ($env.PATH | describe) == "string" {
            $env.PATH = ($env.PATH | split row (char esep))
        }
    }
]

# $env.config.hooks.pre_execution 

# Atuin shell history
source ~/.local/share/atuin/init.nu

# Broot file manager
source ~/.config/nushell/broot.nu

# Postgres (psql → nushell tables, password via 1Password)
source ~/.config/nushell/pg.nu

# ============================================================
# COMPLETIONS
# ============================================================

# Just completions
source ~/.config/nushell/just-completions.nu

# jackscripts completions
source ~/repos/jackscripts/nushell/linear-triage-sla-completions.nu
source ~/repos/jackscripts/nushell/triage-completions.nu
source ~/repos/jackscripts/nushell/ws-sweep-completions.nu

# ${UserConfigDir}/nushell/config.nu
source $"($nu.cache-dir)/carapace.nu"

# Git completions (from nu_scripts)
use ~/.config/nushell/nu_scripts/custom-completions/git/git-completions.nu *

def --env aws-1pass [
    --base-profile(-b): string = "default"
    --region(-r): string = "eu-west-2"
    --duration(-d): int = 43200
    --serial(-s): string = ""                # MFA device ARN; defaults to $env.AWS_MFA_SERIAL
] {
    for command in [aws op] {
        if (which $command | is-empty) {
            error make {msg: $"($command) not found"}
        }
    }
    # The MFA device ARN carries the AWS account id, so it lives in ~/.secrets
    # (AWS_MFA_SERIAL), not in this tracked file.
    let serial = if ($serial | is-empty) {
        $env.AWS_MFA_SERIAL? | default ""
    } else { $serial }
    if ($serial | is-empty) {
        error make {msg: "No MFA serial: set AWS_MFA_SERIAL in ~/.secrets or pass --serial"}
    }

    let otp = (^op item get AWS --otp | complete)
    if $otp.exit_code != 0 {
        error make {msg: "Failed to get TOTP from 1Password (item: AWS)"}
    }

    let session = (
       ^aws sts get-session-token
         --profile $base_profile
         --serial-number $serial
         --token-code ($otp.stdout | str trim)
         --duration-seconds $duration
       | complete
     )

    if $session.exit_code != 0 {
        error make {msg: "Failed to get session token (bad MFA code? missing permission? wrong profile?)"}
    }

    let credentials = (
       $session.stdout
       | from json
       | get Credentials
     )

    $env.AWS_ACCESS_KEY_ID = $credentials.AccessKeyId
    $env.AWS_SECRET_ACCESS_KEY = $credentials.SecretAccessKey
    $env.AWS_SESSION_TOKEN = $credentials.SessionToken
    $env.AWS_REGION = $region
    $env.AWS_DEFAULT_REGION = $region
    $env.AWS_MFA_SESSION_EXPIRATION = $credentials.Expiration

    ^aws configure set aws_access_key_id $credentials.AccessKeyId --profile mfa
    ^aws configure set aws_secret_access_key $credentials.SecretAccessKey --profile mfa
    ^aws configure set aws_session_token $credentials.SessionToken --profile mfa
    ^aws configure set region $region --profile mfa

    print $"AWS MFA session active, expires: ($credentials.Expiration)"
}

# ============================================================
# PATH ADDITIONS (must be at end to survive direnv/atuin)
# ============================================================

# pnpm global installs
$env.PNPM_HOME = ($env.HOME | path join "Library/pnpm")
$env.PATH = ($env.PATH | prepend $env.PNPM_HOME)

# Worktree scripts
$env.PATH = ($env.PATH | prepend ($env.HOME | path join "masref/core/bin"))

# Atuin
$env.PATH = ($env.PATH | prepend ($env.HOME | path join ".atuin/bin"))

# ============================================================
# ZELLIJ AUTO-START (iTerm only)
# ============================================================

if ($env.TERM_PROGRAM? == "iTerm.app") and ($env.ZELLIJ? | is-empty) {
    zellij
    if $env.ZELLIJ_AUTO_EXIT? == "true" { exit }
}
