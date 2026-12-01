#!/bin/bash
# Auto-sync Obsidian vault → Quartz → Cloudflare Pages
# Run via launchd every 15 min. Only builds and deploys if content changed.

PORTFOLIO_DIR="${PORTFOLIO_DIR:-/Users/benwaraiotoko/Documents/GitHub/Bwo_Portfolio}"
VAULT="${VAULT:-$HOME/Documents/Obsidian/bwo-second-brain}"
LOG="$HOME/Library/Logs/portfolio-sync.log"

timestamp() { date '+%Y-%m-%d %H:%M:%S'; }
log() { echo "[$(timestamp)] $*" >> "$LOG"; }

cd "$PORTFOLIO_DIR" || { log "ERROR: portfolio dir not found"; exit 1; }

log "--- sync started ---"

# ---------------------------------------------------------------------------
# GUARD 1 — private vault areas are never publishable.
# Added 2026-12-01 after a near-miss: 5 weekly security audits (real 10.10.x
# IPs, open HIGH findings), one model benchmark and one personal sale listing
# were sitting on `publish: true` and one sync away from the public site.
#
# Two constraints learned the hard way, do not "simplify" them:
#  - Frontmatter only. A note may *quote* `publish: true` in its body without
#    being publishable itself (2-Areas/Perso/Portfolio.md documents the
#    convention, and a body-wide grep blocked a deploy at 16:09).
#  - Pure bash file reads, no helper binary. Under launchd, spawning python3
#    makes macOS raise a Documents-folder TCC prompt that no agent can display:
#    the job then sleeps forever with zero CPU (observed 16:10,
#    AUTHREQ_PROMPTING on python3.15). `find` and the `read` builtin run as
#    children of /bin/bash, the binary that actually holds the FDA grant.
# ---------------------------------------------------------------------------
is_publishable() {  # $1 = file; returns 0 if its frontmatter says publish: true
    local line fm=0
    while IFS= read -r line || [ -n "$line" ]; do
        if [ "$line" = "---" ]; then
            fm=$((fm + 1))
            [ "$fm" -ge 2 ] && return 1
            continue
        fi
        [ "$fm" -eq 1 ] || continue
        [[ "$line" =~ ^publish:[[:space:]]*true[[:space:]]*$ ]] && return 0
    done < "$1"
    return 1
}

GUARD_HITS=""
while IFS= read -r f; do
    is_publishable "$f" && GUARD_HITS="${GUARD_HITS}${f}"$'\n'
done < <(find "$VAULT/3-Resources/HomeLab/Rapports" \
              "$VAULT/3-Resources/HomeLab/Hermes" \
              "$VAULT/2-Areas" -type f -name '*.md' 2>/dev/null)

if [ -n "$GUARD_HITS" ]; then
    while IFS= read -r line; do
        [ -n "$line" ] && log "   $line"
    done <<< "$GUARD_HITS"
    log "GUARD ABORT: publish:true in the frontmatter of a private vault note — nothing synced, built or pushed."
    log "Fix: set publish: false on those files, or move them out of the private trees."
    exit 1
fi

# Sync vault → content/
/usr/bin/python3 scripts/sync-obsidian.py >> "$LOG" 2>&1

# Regenerate homepage "Latest" section (between auto markers in content/index.md)
/usr/bin/python3 scripts/update-latest.py >> "$LOG" 2>&1

# ---------------------------------------------------------------------------
# GUARD 2 — no real internal IP may reach the built site.
# Catches the case where a *new* file is legitimately publishable but carries
# a real address instead of the 192.168.1.x decoy scheme.
# ---------------------------------------------------------------------------
if grep -rqE --include="*.md" "10\.10\.[0-9]+\.[0-9]+" content/ 2>/dev/null; then
    log "GUARD ABORT: real 10.10.x address found in content/ — nothing built or pushed:"
    grep -rlE --include="*.md" "10\.10\.[0-9]+\.[0-9]+" content/ | while IFS= read -r f; do log "   $f"; done
    exit 1
fi

# Only build and deploy if something changed
if [ -n "$(git status --porcelain)" ]; then
    log "Changes detected — building..."
    # NEVER use `npx quartz build` here: under launchd (no TTY) npx can hang
    # forever waiting for install confirmation (31h zombie, 2026-09-29).
    node ./quartz/bootstrap-cli.mjs build < /dev/null >> "$LOG" 2>&1

    # Stage content/ explicitly: never `git add -A`, so a stray file elsewhere
    # in the repo can never ride along into a deploy.
    git add content/
    if git diff --cached --quiet; then
        log "Working tree dirty but no content/ change — nothing to deploy"
    else
        git commit -m "auto-sync: $(timestamp)" >> "$LOG" 2>&1
        if git push >> "$LOG" 2>&1; then
            log "Deployed successfully"
        else
            log "ERROR: git push failed — changes committed locally only"
        fi
    fi
else
    log "No changes, skipping build"
fi
