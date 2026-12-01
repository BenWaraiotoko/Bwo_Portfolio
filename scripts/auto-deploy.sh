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
# If any file in these trees says publish: true, nothing is deployed at all.
# ---------------------------------------------------------------------------
PRIVATE_AREAS=(
    "$VAULT/3-Resources/HomeLab/Rapports"
    "$VAULT/3-Resources/HomeLab/Hermes"
    "$VAULT/2-Areas"
)
LEAKS=""
for area in "${PRIVATE_AREAS[@]}"; do
    [ -d "$area" ] || continue
    hit=$(grep -rl --include="*.md" -E "^publish:[[:space:]]*true" "$area" 2>/dev/null)
    [ -n "$hit" ] && LEAKS="${LEAKS}${hit}"$'\n'
done
if [ -n "$LEAKS" ]; then
    log "GUARD ABORT: publish:true found in a private vault area — nothing synced, built or pushed:"
    printf '%s' "$LEAKS" | sed '/^$/d' | while IFS= read -r f; do log "   $f"; done
    log "Fix: set publish: false on those files, or move them out of the private trees."
    exit 1
fi

# Sync vault → content/
python3 scripts/sync-obsidian.py >> "$LOG" 2>&1

# Regenerate homepage "Latest" section (between auto markers in content/index.md)
python3 scripts/update-latest.py >> "$LOG" 2>&1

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
