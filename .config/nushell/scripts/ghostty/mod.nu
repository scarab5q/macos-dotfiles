# User-level Ghostty module so injected `use ghostty *` works in Macterm/Ghostty nushell launches.
def has_feature [feature: string] {
  $feature in ($env.GHOSTTY_SHELL_FEATURES | default "" | split row ',')
}

export def --wrapped ssh [...args] {
  if not ((has_feature "ssh-env") or (has_feature "ssh-terminfo")) {
    ^ssh ...$args
    return
  }

  let ghostty = ($env.GHOSTTY_BIN_DIR? | default "") | path join "ghostty"
  mut flags = []
  if not (has_feature "ssh-env") {
    $flags = ($flags ++ ["--forward-env=false"])
  }
  if not (has_feature "ssh-terminfo") {
    $flags = ($flags ++ ["--terminfo=false"])
  }
  ^$ghostty "+ssh" ...$flags "--" ...$args
}

export def --wrapped sudo [...args] {
  mut sudo_args = $args

  if (has_feature "sudo") {
    let sudo_options = (
      $args | take until {|arg|
        not (($arg | str starts-with "-") or ($arg | str contains "="))
      }
    )

    if (not ("-e" in $sudo_options or "--edit" in $sudo_options)) {
      $sudo_args = ($args | prepend "--preserve-env=TERMINFO")
    }
  }

  ^sudo ...$sudo_args
}
