# Secrets from the login Keychain item "shell-secrets" (JSON), filled from 1Password
# by ~/scripts/refresh-secrets. Shell startup never calls `op`, so a new shell gets
# no 1Password prompt and nothing is cached on disk. Sourced from env.nu.

# Loads the Keychain secrets into this shell's environment.
def --env load-secrets [] {
    let found = (^security find-generic-password -s shell-secrets -w | complete)
    if $found.exit_code != 0 {
        print --stderr "no secrets in Keychain: run refresh-secrets"
        return
    }
    $found.stdout | from json | load-env
}

# Re-reads 1Password into the Keychain (one prompt), then loads it into this shell.
def --env refresh-secrets [] {
    ^($env.HOME | path join "scripts/refresh-secrets")
    load-secrets
}

load-secrets
