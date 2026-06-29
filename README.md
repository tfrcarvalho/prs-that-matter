# prs-that-matter (`ptm`)

> **macOS only.** Scheduling (launchd), desktop notifications (terminal-notifier),
> the menu-bar app (SwiftBar), and copy/open all rely on macOS facilities.

The PRs that actually need you — reviews you owe, your own PRs that are stuck, and
changes in paths you watch — in your macOS terminal and menu bar.

- **Awaiting my review** — PRs where you're a requested reviewer.
- **Your PRs** — your own open PRs, each flagged with whether the ball is in *your* court.
- **Watched paths** — any open PR (even ones you don't review/author) that touches file paths you care about.

It surfaces these three ways: a terminal table (`ptm`), macOS notifications on a
schedule, and a SwiftBar menu-bar dropdown with click-to-open (also copies the PR
URL to your clipboard) and per-PR snooze.

## Requirements

- **macOS** — uses launchd for scheduling, and `pbcopy`/`open` for the click action
- [`gh`](https://cli.github.com) (authenticated: `gh auth login`) and `jq`
- `terminal-notifier` for macOS notifications — `brew install terminal-notifier`
- [SwiftBar](https://swiftbar.app) for the menu bar (optional) — the installer can add it

## Install

```sh
git clone <repo-url> ~/Projects/prs-that-matter
cd ~/Projects/prs-that-matter
./install.sh
```

This symlinks the `ptm` command into `~/.local/bin` (make sure that's on your
`PATH`), seeds `~/.config/ptm/config`, installs the launchd notifier (runs every
15 min + at login), and optionally sets up SwiftBar.

## Configuration

Edit `~/.config/ptm/config` (see `config.example`):

| Setting | Meaning |
|---------|---------|
| `ORGS` | Orgs to search for awaiting/own PRs |
| `ORG_SHORT` | Display shortening, e.g. `my-org=mo` → `mo/repo` |
| `WATCH` | Watched-path entries: `"SCOPE glob1 glob2 …"` where SCOPE is an org or `owner/repo` |
| `WATCH_LIMIT` | Max open PRs scanned per WATCH entry (cost guard) |
| `NOTIFY_WATCHED` | Notify when a new watched-path PR appears |

Watched example — surface any open PR in the monorepo touching the frontend, plus
any infra change across an org:

```sh
WATCH=(
  "my-org/my-repo frontend/* packages/ui/*"
  "my-org infra/* *.tf"
)
```

Globs use shell-style `*`/`?`, and `*` crosses `/` (so `frontend/*` matches anything under it).

## Usage

```
ptm              # awaiting + reviewed + Your PRs + watched paths
ptm awaiting     # only PRs needing my review
ptm mine         # only my own PRs, with attention status
ptm watched      # only watched-path PRs (reads cache; add --refresh to recompute live)
ptm --owner foo  # override orgs (repeatable)
ptm -h           # full help
```

Subcommands: `ptm agent <cmd>`, `ptm snooze <url> <spec>`, `ptm open <url>`, `ptm notify`.

### "Your PRs" attention codes

The ball is in your court when you see: **CHANGES** (changes requested), **CI**
(failing checks), **CONFLICT** (merge conflict), **BEHIND** (needs rebase),
**READY** (mergeable now), **COMMENTS** (new replies). **STALE** (waiting long on
reviewers) is informational; **WAITING**/**DRAFT** need no action.

### Menu bar

The badge shows `👀 N` (reviews you owe) and `🔧 M` (your PRs needing action).
The dropdown lists each group; click a PR to copy its URL and open it. Each
awaiting PR has a **Snooze 1 day / 1 week** submenu; snoozed PRs are hidden until
they wake. Watched-path PRs appear under a `🔭 Watched paths` section.

## Background notifier

`ptm agent` manages the launchd job and is also the data producer for the menu
(it writes caches under `~/.cache/ptm/`, so the menu makes no API calls):

```
ptm agent status | run | log | reload | uninstall
ptm agent menubar-install   # install/point SwiftBar at this repo's plugin
```

## Snooze

```
ptm snooze <pr-url> 1d|1w|3d|clear
```
Also available from the menu. Snoozes auto-expire.

## Uninstall

```sh
ptm agent uninstall
rm ~/.local/bin/ptm
# optional: rm -rf ~/.config/ptm ~/.cache/ptm
```
