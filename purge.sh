#!/usr/bin/env bash
# Reset the contribution-art repo: delete + recreate + re-encode.
#
# This is the PRIMARY weekly mechanism (invoked by weekly-purge.sh via
# launchd): GitHub RETAINS contribution events across force-pushes, so a
# repo reset is the only reliable way to re-pin the art to the sliding
# 53-week window.  Needs `gh` with the delete_repo scope (local login
# has it: `gh auth refresh -s delete_repo`).  Idempotent: safe if a
# previous run died halfway (repo already gone / already present).
set -euo pipefail
cd "$(dirname "$0")"
REPO="${1:-leoldev/leoldev-graph}"
case "$REPO" in
  */*) : ;;
  *) echo "purge: pass owner/repo (got '$REPO')" >&2; exit 1 ;;
esac
ART_OWNER="${ART_OWNER:-${REPO%%/*}}"
# launchd inherits no gh session: pin the repo owner's token, or the delete
# runs as whatever account happens to be active and fails with 403. Resolved
# ONCE and reused for the API calls and the re-encode push URL: an empty
# GH_TOKEN counts as unset in gh and silently falls back to the active login.
ART_TOKEN="${ART_TOKEN:-$(gh auth token -u "$ART_OWNER" 2>/dev/null || true)}"
if [ -z "$ART_TOKEN" ]; then
  echo "purge: no gh token for '$ART_OWNER' (gh auth switch --user $ART_OWNER)" >&2
  exit 1
fi
export GH_TOKEN="$ART_TOKEN"

if gh repo view "$REPO" >/dev/null 2>&1; then
  gh repo delete "$REPO" --yes
  echo "deleted $REPO"
  sleep 5
else
  echo "$REPO already absent — skipping delete"
fi

if gh repo view "$REPO" >/dev/null 2>&1; then
  echo "error: repo still exists after delete" >&2
  exit 1
fi

# No --add-readme: a placeholder README commit would leave a stray
# contribution event after recode.sh's force-push of chunk 1.
gh repo create "$REPO" --public \
  --description "white '@leoldev' + LinkedIn tile on an inverted gradient — generated contribution art"
echo "recreated $REPO"

# authenticated push URL (never echoed: recode.sh strips credentials when printing)
REMOTE_URL="${REMOTE_URL:-https://x-access-token:${ART_TOKEN}@github.com/${REPO}.git}" \
ART_NAME="${ART_NAME:-leoldev}" \
ART_EMAIL="${ART_EMAIL:-341686751+leoldev@users.noreply.github.com}" \
  ./recode.sh
echo "re-encoded $REPO — graph rebuilds within 24h"
