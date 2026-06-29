#!/usr/bin/env bash
# <xbar.title>ptm</xbar.title>
# <xbar.version>v1.1</xbar.version>
# <xbar.desc>Open PRs awaiting my review, my own PRs needing action, and watched paths.</xbar.desc>
#
# Persistent menu-bar companion to `ptm notify`. Renders the cache files
# that the notify job maintains (no GitHub API calls of its own). Refresh
# cadence is encoded in the filename (.5m. = every 5 minutes).

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/ptm"
cache="$cache_dir/seen-awaiting.tsv"
search_url="https://github.com/pulls?q=is%3Aopen+is%3Apr+review-requested%3A%40me"

# Sibling scripts live in <repo>/bin (this plugin is <repo>/swiftbar/...).
plugin_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bin_dir="$(dirname "$plugin_dir")/bin"
agent="$bin_dir/ptm-agent"
opener="$bin_dir/ptm-open"        # click helper: copy URL to clipboard, then open
snoozer="$bin_dir/ptm-snooze"

# Cache missing → launchd job has never run. Don't error; nudge to install.
if [[ ! -f "$cache" ]]; then
    echo "👀 –"
    echo "---"
    echo "ptm cache not found | color=#888888"
    echo "Run: ptm agent install | bash=$agent param1=install terminal=true"
    exit 0
fi

# Snooze state: ~/.cache/ptm/snoozed.tsv (url <TAB> until_epoch <TAB> label).
# Snoozed PRs (until_epoch in the future) are hidden from the list/count.
now=$(date +%s)
snz="$cache_dir/snoozed.tsv"
[[ -f "$snz" ]] || snz=/dev/null

# Counts split into visible (not snoozed) vs snoozed. FILENAME (not NR) is used
# to tell the two files apart so an empty/absent snooze file is handled safely.
read -r visible_count snoozed_count < <(awk -F'\t' -v now="$now" -v snzfile="$snz" '
    FILENAME==snzfile { if ($2+0 > now) s[$1]=1; next }
    { if ($1 in s) sn++; else vis++ }
    END { print vis+0, sn+0 }' "$snz" "$cache")

# My own PRs needing action (from mine.tsv, written by `ptm notify`).
mine_file="$cache_dir/mine.tsv"
[[ -f "$mine_file" ]] || mine_file=/dev/null
mine_action_count=$(awk -F'\t' '$5 ~ /^(CHANGES|CI|CONFLICT|BEHIND|READY|COMMENTS)$/ {c++} END{print c+0}' "$mine_file")

# Menu bar title: 👀 = reviews I owe, 🔧 = my PRs needing action. Dim when idle.
title="👀 $visible_count"
[[ "$visible_count" -eq 0 ]] && title="👀"
[[ "$mine_action_count" -gt 0 ]] && title="$title  🔧 $mine_action_count"
if [[ "$visible_count" -eq 0 && "$mine_action_count" -eq 0 ]]; then
    echo "$title | color=#888888"
else
    echo "$title"
fi
echo "---"

if [[ "$visible_count" -eq 0 ]]; then
    if [[ "$snoozed_count" -gt 0 ]]; then
        echo "No active PRs · $snoozed_count snoozed 😴 | color=#888888"
    else
        echo "No PRs awaiting review ✅ | color=#888888"
    fi
fi

# Render visible PRs, then a Snoozed section. cache columns:
#   url<TAB>number<TAB>repo<TAB>title<TAB>author<TAB>updated
# Per PR: a clickable title line (copy+open) and a dimmed author·date line that
# also carries a Snooze submenu. The Snoozed (N) section lists hidden PRs; a
# click wakes them. author/date may be empty if the cache predates the schema.
awk -F'\t' -v now="$now" -v snzfile="$snz" -v opener="$opener" -v snoozer="$snoozer" '
    FILENAME==snzfile { if ($2+0 > now) { s[$1]=1; lbl[$1]=$3 } next }
    {
        url=$1; num=$2; short=$3; title=$4; author=$5; date=$6   # repo is pre-shortened in cache
        gsub(/\|/, "/", title)          # | is the SwiftBar param separator
        if (url in s) {
            sn++
            snz_text[sn] = sprintf("%s #%s  %s", short, num, title)
            snz_url[sn]  = url
            snz_lbl[sn]  = lbl[url]
            next
        }
        printf "%s #%s  %s | bash=%s param1=%s terminal=false length=70\n", short, num, title, opener, url
        sep = (author != "" && date != "") ? " · " : ""
        printf "%s%s%s | size=11 color=#888888 trim=false\n", author, sep, date
        printf "--😴 Snooze 1 day | bash=%s param1=%s param2=1d terminal=false refresh=true\n", snoozer, url
        printf "--😴 Snooze 1 week | bash=%s param1=%s param2=1w terminal=false refresh=true\n", snoozer, url
        printf "--🔗 Copy link & open | bash=%s param1=%s terminal=false\n", opener, url
    }
    END {
        if (sn > 0) {
            print "---"
            printf "😴 Snoozed (%d) — click to wake | color=#888888\n", sn
            for (i = 1; i <= sn; i++)
                printf "--%s · until %s | bash=%s param1=%s param2=clear terminal=false refresh=true\n", \
                       snz_text[i], snz_lbl[i], snoozer, snz_url[i]
        }
    }
' "$snz" "$cache"

# My PRs section (from mine.tsv): attention-first, each with a reason icon.
if [[ "$mine_file" != /dev/null ]]; then
    echo "---"
    awk -F'\t' -v opener="$opener" '
        BEGIN{
            rank["CHANGES"]=1; rank["CI"]=2; rank["CONFLICT"]=3; rank["BEHIND"]=4; rank["READY"]=5;
            rank["COMMENTS"]=6; rank["STALE"]=7; rank["WAITING"]=8; rank["DRAFT"]=9
            ic["CHANGES"]="🔴"; ic["CI"]="❌"; ic["CONFLICT"]="⚠️"; ic["BEHIND"]="⬆️"; ic["READY"]="✅";
            ic["COMMENTS"]="💬"; ic["STALE"]="🕒"; ic["WAITING"]="⚪"; ic["DRAFT"]="✏️"
        }
        {
            n++; url[n]=$1; num[n]=$2; rp[n]=$3; title[n]=$4; reason[n]=$5   # repo pre-shortened
            k=rank[$5]; if (k=="") k=8; rk[n]=k
            if (k<=6) act++
        }
        END{
            if (n==0) { print "My PRs: none open | color=#888888"; exit }
            printf "🔧 My PRs (%d need action) | color=#888888\n", act+0
            for (a=1;a<=n;a++) ord[a]=a
            for (a=1;a<=n;a++) for (b=a+1;b<=n;b++) if (rk[ord[b]]<rk[ord[a]]) { t=ord[a]; ord[a]=ord[b]; ord[b]=t }
            for (a=1;a<=n;a++) {
                i=ord[a]; t=title[i]; gsub(/\|/,"/",t)
                printf "%s %s #%s  %s | bash=%s param1=%s terminal=false length=70\n", \
                       ic[reason[i]], rp[i], num[i], t, opener, url[i]
            }
        }
    ' "$mine_file"
fi

# Watched-paths section (from watched.tsv): open PRs touching configured paths.
watched_file="$cache_dir/watched.tsv"
if [[ -s "$watched_file" ]]; then
    echo "---"
    awk -F'\t' -v opener="$opener" '
        { n++; url[n]=$1; rp[n]=$3; num[n]=$2; t=$4; gsub(/\|/,"/",t); title[n]=t }
        END{
            printf "🔭 Watched paths (%d) | color=#888888\n", n
            for (i=1;i<=n;i++)
                printf "%s #%s  %s | bash=%s param1=%s terminal=false length=70\n", \
                       rp[i], num[i], title[i], opener, url[i]
        }
    ' "$watched_file"
fi

echo "---"
echo "🔄 Refresh now | bash=$agent param1=run terminal=false refresh=true"
echo "Open all on GitHub | href=$search_url"
