#!/usr/bin/env bash
# Install prs-that-matter: symlink the `ptm` command, seed config, set up the
# launchd notifier, and (optionally) the SwiftBar menu-bar indicator.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bindir="$HOME/.local/bin"
cfgdir="${XDG_CONFIG_HOME:-$HOME/.config}/ptm"

echo "Installing prs-that-matter from $repo"

# 1. Required tools.
for t in gh jq; do
    command -v "$t" >/dev/null 2>&1 || { echo "error: missing required tool '$t'" >&2; exit 1; }
done
command -v terminal-notifier >/dev/null 2>&1 || \
    echo "note: terminal-notifier not found — needed for notifications (brew install terminal-notifier)"

# 2. Symlink the single `ptm` command onto PATH. Its subcommands (agent, snooze,
#    open) are sibling scripts it resolves relative to the repo, so only `ptm`
#    needs to be on PATH.
mkdir -p "$bindir"
ln -sf "$repo/bin/ptm" "$bindir/ptm"
echo "  linked $bindir/ptm"
case ":$PATH:" in
    *":$bindir:"*) ;;
    *) echo "WARNING: $bindir is not on your PATH — add it, e.g.:  export PATH=\"\$HOME/.local/bin:\$PATH\"" ;;
esac

# 3. Seed config (never overwrite an existing one).
mkdir -p "$cfgdir"
if [[ -f "$cfgdir/config" ]]; then
    echo "  config exists at $cfgdir/config (left untouched)"
else
    cp "$repo/config.example" "$cfgdir/config"
    echo "  seeded config at $cfgdir/config — edit ORGS and WATCH to taste"
fi

# 4. Background notifier (launchd, every 15 min + at login).
"$bindir/ptm" agent install

# 5. Optional SwiftBar menu-bar indicator.
if [[ -t 0 ]]; then
    read -r -p "Install the SwiftBar menu-bar indicator? [y/N] " ans
    [[ "${ans:-}" =~ ^[Yy] ]] && "$bindir/ptm" agent menubar-install
else
    echo "non-interactive: skipping SwiftBar (run 'ptm agent menubar-install' to add it)"
fi

echo "Done. Try:  ptm   (and 'ptm -h' for options)"
