# Source this in a Nushell session when secrets are needed:
#   source ~/.config/nushell/load-secrets.nu
let secrets_file = ($env.HOME | path join ".secrets")
if not ($secrets_file | path exists) {
    return
}
if (which op | is-empty) {
    print --stderr "op CLI not found; secrets not loaded"
    return
}

let injected = (^op inject -i $secrets_file | complete)
if $injected.exit_code != 0 {
    print --stderr "Failed to load secrets from 1Password"
    return
}

$injected.stdout
| lines
| parse "export {name}={value}"
| reduce -f {} { |it, acc| $acc | upsert $it.name ($it.value | str trim --char '"') }
| load-env
