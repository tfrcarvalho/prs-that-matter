#!/usr/bin/env bash
# Shared config + helpers for the ptm (prs-that-matter) toolset. Source this:
#   source "$(dirname "${BASH_SOURCE[0]}")/ptm-common.sh"
#
# Defaults below are overridden by ~/.config/ptm/config (if present), so the
# tool works out of the box but every user can tune it without editing scripts.

# ---- defaults (override in the config file) ----
ORGS=()                                              # PR search scope; empty = all orgs you can access
ORG_SHORT=()                                         # display shortening, e.g. (myorg=mo) -> mo/repo
WATCH=()                                             # watched-path entries (see README)
WATCH_LIMIT=100                                      # max PRs scanned per WATCH entry
NOTIFY_WATCHED=true                                  # notify on new watched-path PRs

# ---- load user config ----
mp_config_file="${XDG_CONFIG_HOME:-$HOME/.config}/ptm/config"
# shellcheck disable=SC1090
[[ -f "$mp_config_file" ]] && source "$mp_config_file"

# Cache dir shared by all surfaces (notify producer writes, menu reads).
mp_cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/ptm"

# Emit the ORG_SHORT map as a JSON object (for jq --argjson). Empty map -> {}.
mp_short_json() {
    local pair out=""
    for pair in "${ORG_SHORT[@]}"; do
        [[ "$pair" == *=* ]] || continue
        out+="\"${pair%%=*}\":\"${pair#*=}\","
    done
    printf '{%s}' "${out%,}"
}

# jq helper text: define `shortrepo($m)` that maps "owner/repo" using the map.
# Usage in a jq program:  ... | shortrepo($short)   with --argjson short "$(mp_short_json)"
mp_jq_shortrepo='def shortrepo($m): . as $r | ($r|split("/")) as $p | (($m[$p[0]] // $p[0]) + "/" + ($p[1:]|join("/")));'

# Build gh --owner flags from an array of orgs.
mp_owner_flags() {
    local o
    owner_flags=()
    for o in "$@"; do owner_flags+=(--owner "$o"); done
}
